# SplitRight — Technical Specification

## Architecture Overview

```
┌─────────────────────────────────────┐
│         Flutter App (iOS + Android) │
│  Riverpod · GoRouter · supabase_flutter │
└────────────────┬────────────────────┘
                 │
                 ▼
┌─────────────────────────────────────┐
│            Supabase                 │
│  ┌─────────┐  ┌──────────────────┐  │
│  │ Auth    │  │ Edge Functions   │  │
│  │ (OTP)   │  │ (Deno/TypeScript)│  │
│  └─────────┘  └──────────────────┘  │
│  ┌─────────┐  ┌──────────────────┐  │
│  │Realtime │  │ Storage          │  │
│  │ (CDC)   │  │ (receipts)       │  │
│  └─────────┘  └──────────────────┘  │
│  ┌───────────────────────────────┐  │
│  │     PostgreSQL                │  │
│  │  (ledger, expenses, users)    │  │
│  └───────────────────────────────┘  │
└─────────────────────────────────────┘
```

All backend logic runs inside Supabase. No separate server to host or maintain.

---

## Database Schema

### Design Principles

- `users` contains **only phone-verified registered accounts**
- Unregistered / name-only contacts live in `user_contacts` only — never in `users`
- `ledger_entries` is **append-only** — nothing is ever updated or deleted
- Balances are always **computed** from ledger entries, never stored as primary data
- `user_pair_summaries` is a denormalised performance table updated via Postgres trigger
- All phone numbers stored in **E.164 format** (+91XXXXXXXXXX)
- All monetary values in `numeric(12,2)` — never floats

---

### Table: `users`

Registered, phone-verified accounts only.

| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | uuid | PK, default gen_random_uuid() | |
| `phone_number` | text | UNIQUE NOT NULL | E.164 format |
| `name` | text | NOT NULL | Self-chosen |
| `avatar_url` | text | | nullable |
| `created_at` | timestamptz | NOT NULL DEFAULT now() | |
| `updated_at` | timestamptz | NOT NULL DEFAULT now() | |

---

### Table: `user_contacts`

Every person a user interacts with — registered or not. Personal ledger entries for name-only contacts live here.

| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | uuid | PK | |
| `owner_user_id` | uuid | NOT NULL FK → users | Who added this contact |
| `linked_user_id` | uuid | FK → users, nullable | Set when contact joins SplitRight |
| `display_name` | text | | nullable — owner-entered name; only used when contact is not linked to a registered user |
| `phone_number` | text | | nullable — unverified claim |
| `created_at` | timestamptz | NOT NULL DEFAULT now() | |

**Display logic**: if `linked_user_id` is set, show `users.name` from the linked account (always up to date). Otherwise show `display_name`. If neither is set, prompt the owner to enter a name.

**Linking flow**:
- Phone number added → when that person signs up, `linked_user_id` auto-set by backend
- Name-only → owner manually links via search; backend sets `linked_user_id`
- No ledger entry repointing ever needed

---

### Table: `expenses`

The human-readable record of what happened and why.

| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | uuid | PK | |
| `paid_by_user_id` | uuid | FK → users, nullable | Set when payer is a registered user |
| `paid_by_contact_id` | uuid | FK → user_contacts, nullable | Set when payer is an unregistered contact |
| `title` | text | NOT NULL | |
| `total_amount` | numeric(12,2) | NOT NULL | Always positive |
| `currency` | char(3) | NOT NULL DEFAULT 'INR' | |
| `split_type` | text | NOT NULL | 'percentage' \| 'amount' \| 'shares' |
| `tag_id` | uuid | FK → tags, nullable | One tag per expense |
| `expense_date` | date | NOT NULL | |
| `receipt_url` | text | | nullable |
| `notes` | text | | nullable |
| `created_by_user_id` | uuid | NOT NULL FK → users | |
| `created_at` | timestamptz | NOT NULL DEFAULT now() | |
| `updated_at` | timestamptz | NOT NULL DEFAULT now() | |
| `deleted_at` | timestamptz | | nullable — soft delete only |

**Constraint**: exactly one of `paid_by_user_id` / `paid_by_contact_id` must be non-null (`num_nonnulls(...) = 1`).

---

### Table: `expense_shares`

The split breakdown — who owes what within a specific expense. Includes the payer's own share (even though no ledger entry is created for it).

| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | uuid | PK | |
| `expense_id` | uuid | NOT NULL FK → expenses | |
| `user_id` | uuid | FK → users, nullable | Set if participant is registered |
| `contact_id` | uuid | FK → user_contacts, nullable | Set if participant is unregistered |
| `share_amount` | numeric(12,2) | NOT NULL | Always calculated and stored regardless of split type |
| `share_percentage` | numeric(5,2) | | nullable — dual use: stores the percentage value for 'percentage' splits, or the share weight (e.g. 2, 1) for 'shares' splits; stored for display/recompute only |
| `created_at` | timestamptz | NOT NULL DEFAULT now() | |
| `deleted_at` | timestamptz | | nullable — soft delete for edits |

**Constraint**: exactly one of `user_id` / `contact_id` must be non-null.

---

### Table: `tags`

Ephemeral labels for organising expenses. No accounting state — just a name.

| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | uuid | PK | |
| `name` | text | NOT NULL | |
| `created_by_user_id` | uuid | NOT NULL FK → users | |
| `created_at` | timestamptz | NOT NULL DEFAULT now() | |

**Constraint**: `UNIQUE(LOWER(name), created_by_user_id)` — tag names are case-insensitively unique per creator.

**Tag autocomplete**: when the user types in the tag field during expense creation/editing, the client queries existing tags for that user (`ILIKE '%input%'`) and shows a suggestion list. Selecting a suggestion reuses the existing tag; typing a new name creates a new one on submit.

---

### Table: `ledger_entries`

The financial record — every debt created and every settlement made. **Append-only.**

| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | uuid | PK | |
| `from_user_id` | uuid | FK → users, nullable | Debtor — registered user |
| `from_contact_id` | uuid | FK → user_contacts, nullable | Debtor — unregistered contact |
| `to_user_id` | uuid | FK → users, nullable | Creditor — registered user |
| `to_contact_id` | uuid | FK → user_contacts, nullable | Creditor — unregistered contact |
| `amount` | numeric(12,2) | NOT NULL | Always positive |
| `currency` | char(3) | NOT NULL DEFAULT 'INR' | |
| `entry_type` | text | NOT NULL | 'expense_split' \| 'expense_reversal' \| 'settlement' \| 'write_off' |
| `expense_id` | uuid | FK → expenses, nullable | null for settlements and write-offs |
| `expense_share_id` | uuid | FK → expense_shares, nullable | null for settlements and write-offs |
| `recorded_at` | timestamptz | NOT NULL DEFAULT now() | |
| `created_by_user_id` | uuid | NOT NULL FK → users | |
| `note` | text | | nullable — e.g. "UPI payment" |

**Constraints**:
- Exactly one of `from_user_id` / `from_contact_id` must be non-null
- Exactly one of `to_user_id` / `to_contact_id` must be non-null
- `from_*` and `to_*` must not resolve to the same person

**entry_type semantics**:
- `expense_split` — debt created when an expense is recorded
- `expense_reversal` — equal-and-opposite entry written when an expense is edited (cancels original)
- `settlement` — money paid back (outside the app, manually recorded)
- `write_off` — creditor forgives the debt; no money changes hands

---

### Table: `user_pair_summaries`

Denormalised home screen data. Updated by Postgres trigger on every `ledger_entries` insert. Nightly consistency check job recomputes from scratch.

| Column | Type | Constraints | Notes |
|---|---|---|---|
| `user_a_id` | uuid | FK → users | Always the lesser UUID (canonical ordering) |
| `user_b_id` | uuid | FK → users | Always the greater UUID |
| `net_balance` | numeric(12,2) | NOT NULL | Positive = user_a owes user_b |
| `oldest_unsettled_date` | date | | Date of first unpaid expense between this pair |
| `last_activity_at` | timestamptz | | |

**Primary key**: (`user_a_id`, `user_b_id`)

Note: this table only covers registered user pairs. Balances with unregistered contacts are computed on-demand.

---

### Table: `push_tokens`

| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | uuid | PK | |
| `user_id` | uuid | NOT NULL FK → users | |
| `token` | text | NOT NULL | |
| `platform` | text | NOT NULL | 'ios' \| 'android' |
| `created_at` | timestamptz | NOT NULL DEFAULT now() | |

**Unique constraint**: (`user_id`, `token`)

---

## Indexes

```sql
-- Balance computation between two registered users
CREATE INDEX idx_ledger_from_user ON ledger_entries (from_user_id, recorded_at DESC);
CREATE INDEX idx_ledger_to_user ON ledger_entries (to_user_id, recorded_at DESC);
CREATE INDEX idx_ledger_from_contact ON ledger_entries (from_contact_id, recorded_at DESC);
CREATE INDEX idx_ledger_to_contact ON ledger_entries (to_contact_id, recorded_at DESC);

-- Expense lookup by tag (for settlement suggestion)
CREATE INDEX idx_expenses_tag ON expenses (tag_id) WHERE deleted_at IS NULL;

-- Expense shares lookup
CREATE INDEX idx_shares_expense ON expense_shares (expense_id) WHERE deleted_at IS NULL;
CREATE INDEX idx_shares_user ON expense_shares (user_id) WHERE deleted_at IS NULL;
CREATE INDEX idx_shares_contact ON expense_shares (contact_id) WHERE deleted_at IS NULL;

-- Contact lookup by phone (for auto-linking on signup)
CREATE INDEX idx_contacts_phone ON user_contacts (phone_number) WHERE phone_number IS NOT NULL;

-- Contact lookup by linked user
CREATE INDEX idx_contacts_linked ON user_contacts (linked_user_id) WHERE linked_user_id IS NOT NULL;

-- Home screen pair summaries
CREATE INDEX idx_pair_summaries_a ON user_pair_summaries (user_a_id, net_balance);
CREATE INDEX idx_pair_summaries_b ON user_pair_summaries (user_b_id, net_balance);
```

---

## Key Algorithms

### Balance Computation (registered user pair)

```sql
SELECT
  SUM(CASE WHEN from_user_id = :a AND to_user_id = :b THEN amount ELSE 0 END) -
  SUM(CASE WHEN from_user_id = :b AND to_user_id = :a THEN amount ELSE 0 END) AS net_balance
FROM ledger_entries
WHERE (from_user_id = :a AND to_user_id = :b)
   OR (from_user_id = :b AND to_user_id = :a);
```

Positive = A owes B. Negative = B owes A.

For unregistered contacts, the same query runs but uses `from_contact_id` / `to_contact_id` columns. When `linked_user_id` is set on the contact, the registered user ID is used instead.

**Linked contact query — both paths required**: When fetching entries for a specific person (e.g., person detail screen), both the contact-ID path and the user-ID path must be queried. Entries written before the contact registered used `from_contact_id` / `to_contact_id`; entries after registration use `from_user_id` / `to_user_id`. Querying only one path produces an incomplete history and causes the person detail balance to differ from the home screen balance (which uses `fetchMyLedgerEntries` — a broader query that catches both paths via `from_user_id = me OR to_user_id = me`).

```dart
// Correct query for a contact who may be linked
.or([
  'and(from_contact_id.eq.$contactId,to_user_id.eq.$myId)',
  'and(from_user_id.eq.$myId,to_contact_id.eq.$contactId)',
  if linkedUserId != null:
    'and(from_user_id.eq.$linkedUserId,to_user_id.eq.$myId)',
    'and(from_user_id.eq.$myId,to_user_id.eq.$linkedUserId)',
].join(','))
```

### Tag Balance Computation

Tag balances must account for settlements even though settlement entries carry no `tag_id`. The correct approach is a two-pass per-person pro-ration:

```
For each person P with a non-zero net balance:
  1. gross_tag[tag] = sum of P's expense_split amounts for each tag (net of reversals)
  2. gross_total    = sum of all P's expense_split amounts (net of reversals, across all tags + untagged)
  3. settlement_ratio = net_balance[P] / gross_total   (= 1.0 if no settlements, 0.0 if fully settled)
  4. tag_contribution[P][tag] = gross_tag[tag] × settlement_ratio

Final tag balance = sum of tag_contribution[P][tag] across all persons P
```

**Why pro-ration works**:
- **Full settlement** (net = 0, ratio = 0): every tag contribution from that person → 0 ✓
- **No settlement** (net = gross, ratio = 1): tag balance = gross expense amounts ✓
- **Partial, single tag**: ratio scales the one tag down proportionally ✓
- **Partial, multiple tags** (a person owes from expenses with different tags): settlement distributes proportionally based on each tag's share of their gross total — no "which tag?" prompt needed ✓

This computation runs entirely client-side in `LedgerRepository.computeTagBalances`. The settlement entries are already in the `fetchMyLedgerEntries` result (they carry `from_user_id = me` or `to_user_id = me`) and reduce the `net_balance` used in step 3.

**Future direction — FIFO attribution**: Pro-rating approximates settlement attribution. A more principled alternative is FIFO: settlements are applied against the oldest expense first, consuming it fully before moving to the next. This gives deterministic per-expense settlement state (each expense is either fully paid, partially paid, or unpaid) and makes tag attribution exact rather than approximate. Deferred to v2.

### Simplified Settlement (per tag)

Runs as a stateless read + compute in an Edge Function. Nothing is written until the user confirms.

```
1. Fetch all expense_shares for expenses with tag_id = :tag
2. Resolve each share to a participant identity
   (use linked_user_id if available, else contact_id)
3. Fetch all ledger_entries linked to those expenses
4. Compute net position per participant:
   net[p] = sum(entries where to = p) - sum(entries where from = p)
5. Separate into creditors (net > 0) and debtors (net < 0)
6. Greedy matching:
   while debtors and creditors remain:
     take largest debtor D and largest creditor C
     payment = min(|D.net|, C.net)
     emit: D pays C payment
     reduce both nets by payment
     remove if zero
7. Return suggested transaction list
```

On user confirmation: write `settlement` ledger entries in a single Postgres transaction.

### Expense Edit (reversal + correction)

```
1. Fetch original expense_shares (non-deleted)
2. Fetch original ledger_entries for this expense
3. In a single transaction:
   a. Write expense_reversal entries (equal and opposite to originals)
   b. Soft-delete original expense_shares (set deleted_at)
   c. Write new expense_shares for updated amounts
   d. Write new expense_split ledger entries
   e. Update expenses row (title, amount, date, notes, split_type)
4. Trigger user_pair_summaries update
```

Constraint: the payer (`paid_by_user_id` / `paid_by_contact_id`) cannot change on edit.

---

## Edge Functions

| Function | Trigger | Responsibility |
|---|---|---|
| `create-expense` | POST | Validate split, write expense + shares + ledger entries atomically |
| `edit-expense` | PATCH | Reversal + correction entries atomically |
| `delete-expense` | DELETE | Soft delete expense + write reversal entries |
| `record-settlement` | POST | Write settlement or write-off ledger entry |
| `suggest-settlement` | GET | Compute simplified settlement for a tag (read-only) |
| `confirm-settlement` | POST | Write confirmed settlement entries from suggestion |
| `link-contact` | POST | Set linked_user_id on user_contacts; auto-link on signup |
| `on-user-signup` | Auth hook | Normalise phone, find matching user_contacts, set linked_user_id |
| `invite` | POST | Generate invite URL with share metadata |
| `register-push-token` | POST | Upsert push token for device |

All functions validate that the calling user is a participant in the operation before writing anything.

---

## Flutter App Architecture

### Design Language

- **Inspiration**: Fold Money (card-based layout, bold numbers) + Splitwise (screen structure familiarity)
- **Typography**: San Francisco (system default — SF Pro on iOS, fallback to system on Android)
- **Numbers**: Bold, large — the balance is always the hero of each screen
- **Primary colour**: `#FF850F` (orange — CTAs, highlights, active states; consistent across both modes)
- **Modes**: Light and dark; user-toggled from Account tab

| Token | Light | Dark |
|---|---|---|
| Background | `#FFF8F0` (warm cream) | `#1A1A1A` |
| Surface / cards | `#FFF8F0` + elevation shadow | `#2A2A2A` |
| Primary text | `#1A1A1A` | `#FFF8F0` |
| Secondary text | `#1A1A1A` at 60% opacity | `#FFF8F0` at 60% opacity |
| Primary action | `#FF850F` | `#FF850F` |

The cream and near-black swap roles between modes — text in light mode becomes the background in dark mode and vice versa.

### Tab Structure

```
┌─────────────────────────────┐
│  Home  │  Ledger  │ Account │   ← bottom nav
└─────────────────────────────┘
              [+]                  ← persistent FAB, always opens add expense
```

**Home tab layout**:
```
┌─────────────────────────────┐
│  Summary card (swipeable)   │  card 1: net · card 2: you owe · card 3: owed to you
├─────────────────────────────┤
│  People / balances    ~60%  │  max 8 shown · "show all" expands inline
├─────────────────────────────┤
│  Tags                 ~20%  │  balance tile per tag · "show all" expands inline
├─────────────────────────────┤
│  Bottom nav + breathing     │
└─────────────────────────────┘
```

**Add expense — 2-screen flow**:
```
Screen 1: Amount · Title · Split with · Paid by
Screen 2: Split mode + inputs · Tag (optional) · Notes button · Receipt button (bottom, Splitwise-style)
```
"Split with" appears before "Paid by" because it is changed on every expense; "Paid by" defaults to the current user and is only adjusted occasionally.

**Ledger tab**: transaction history, grouped by date, filterable by person and tag.

**Account tab**: profile, contacts (+ import from phone), notification preferences, dark/light mode toggle, app version.

### Folder Structure

```
lib/
  main.dart
  app.dart                  # GoRouter setup, app-level Riverpod providers
  core/
    supabase/               # Supabase client init, auth state
    router/                 # Route definitions
    theme/                  # Colours, typography, spacing, dark/light themes
    utils/                  # Phone formatting, currency display, date helpers
  models/                   # Dart data classes mirroring DB types
    user.dart
    contact.dart
    expense.dart
    expense_share.dart
    ledger_entry.dart
    tag.dart
    balance_summary.dart
  repositories/             # Data access layer — all Supabase calls live here
    auth_repository.dart
    expenses_repository.dart
    contacts_repository.dart
    ledger_repository.dart
    tags_repository.dart
    settlement_repository.dart
  providers/                # Riverpod providers — one per domain
    auth_provider.dart
    home_provider.dart
    expense_provider.dart
    contact_provider.dart
    settlement_provider.dart
    ledger_provider.dart
    tags_provider.dart
  screens/
    auth/
      phone_entry_screen.dart
      otp_screen.dart
      onboarding_screen.dart      # name entry on first login
      welcome_screen.dart         # branded moment, auto-transitions to home
    home/
      home_screen.dart
      person_detail_screen.dart
      tag_detail_screen.dart
    ledger/
      ledger_screen.dart          # full history, grouped by date, filterable
    account/
      account_screen.dart
      edit_profile_screen.dart
      contacts_screen.dart
      import_contacts_screen.dart # built last in V1
      notification_prefs_screen.dart
    expense/
      add_expense_screen.dart
      edit_expense_screen.dart
      expense_detail_screen.dart
    settlement/
      record_settlement_screen.dart
      settlement_suggestion_screen.dart
    contacts/
      add_contact_screen.dart
      contact_detail_screen.dart
  widgets/                  # Shared UI components
    balance_tile.dart
    expense_tile.dart
    ledger_entry_tile.dart
    summary_card.dart             # swipeable net/owe/owed cards
    amount_input.dart
    split_selector.dart
    tag_chip.dart
    section_header.dart           # "People", "Tags" headers with "show all"
```

### State Management

**Riverpod** for all state. Pattern:

- `Repository` — raw data access (Supabase calls, no business logic)
- `Provider` / `AsyncNotifierProvider` — business logic, combines repositories
- Screens consume providers; no direct Supabase calls in UI layer

### Navigation

**GoRouter** with named routes. Deep link structure:

```
/                         → home tab
/ledger                   → ledger tab
/account                  → account tab
/expense/new              → add expense (FAB)
/expense/:id              → expense detail
/expense/:id/edit         → edit expense
/person/:contactId        → person balance detail
/tag/:tagId               → tag detail + settlement suggestion
/settle/:contactId        → record settlement
/auth/phone               → phone entry
/auth/otp                 → OTP entry
/auth/onboarding          → name entry (first login only)
/auth/welcome             → branded welcome moment (first login only)
/invite/:token            → invite deep link
```

### Offline Behaviour

- Last-known balances cached via `shared_preferences` on every successful fetch
- "Last updated X ago" indicator shown when offline
- Draft expense stored locally (Riverpod state) if offline; flushed on reconnect
- Settlements and write-offs require network — blocked with clear error if offline

---

## Row Level Security (RLS)

All tables have RLS enabled. Policies:

**`users`**: user can read/update their own row only.

**`user_contacts`**: user can read/write rows where `owner_user_id = auth.uid()`.

**`expenses`**: user can read expenses where they are `paid_by_user_id`, `created_by_user_id`, or appear in `expense_shares`. (Contact-payer expenses are still readable via `created_by_user_id` or share participation.)

**`expense_shares`**: user can read shares for expenses they have access to.

**`ledger_entries`**: user can read entries where they are any of the four participant columns (after resolving contacts via `linked_user_id`).

**`tags`**: user can read tags where `tag_id` appears on any expense they are a participant of (as payer, creator, or share holder). User can write tags where `created_by_user_id = auth.uid()`.

**`user_pair_summaries`**: user can read rows where they are `user_a_id` or `user_b_id`.

**`push_tokens`**: user can read/write their own tokens only.

All writes to `ledger_entries`, `expenses`, and `expense_shares` go through Edge Functions only — direct client writes are blocked via RLS.

---

## Security Notes

- JWT expiry: 7 days with silent refresh via `supabase_flutter`
- Auth tokens stored in Flutter Secure Storage
- Phone numbers treated as PII — never logged
- Receipt images in private Supabase Storage bucket, accessed via signed URLs (1-hour expiry)
- All Edge Functions verify `Authorization` header and validate the calling user is a legitimate participant before any write
