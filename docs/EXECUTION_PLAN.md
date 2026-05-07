# SplitRight — Execution Plan

## Phases Overview

```
Phase 1: Project Setup
Phase 2: Database & Schema
Phase 3: Authentication
Phase 4: Contacts
Phase 5: Expense Core
Phase 6: Home Screen, Ledger Tab & Balances
Phase 7: Settlement
Phase 8: Tags & Simplified Settlement
Phase 9: Invites & Push Notifications
Phase 10: Polish & Launch Prep
```

Dependencies flow top to bottom. Within a phase, tasks marked **parallel** can run simultaneously.

---

## Phase 1 — Project Setup

**Goal**: Empty repo → runnable skeleton on both Flutter and Supabase.

### Manual (you do this)
- [ ] Create Supabase project at supabase.com
- [ ] Note down: project URL, anon key, service role key
- [ ] Install Flutter SDK if not already installed
- [ ] Install Supabase CLI (`brew install supabase/tap/supabase`)

### Automated (Claude Code)
- [ ] Initialise Flutter app in `lib/` with correct package name
- [ ] Add all Flutter dependencies to `pubspec.yaml`
- [ ] Set up folder structure per TECH_SPEC
- [ ] Initialise Supabase CLI project (`supabase init`)
- [ ] Set up `.env` and `.gitignore`
- [ ] Scaffold empty Edge Functions for all 10 functions
- [ ] Verify Flutter app boots and connects to Supabase

**Exit criteria**: Flutter app runs on simulator, Supabase project is reachable, all folders exist.

---

## Phase 2 — Database & Schema

**Goal**: All tables, indexes, triggers, and RLS policies exist in Supabase.

- [ ] Migration: create all 8 tables with correct types and constraints
- [ ] Migration: create all indexes
- [ ] Migration: Postgres trigger for `user_pair_summaries` on `ledger_entries` insert
- [ ] Migration: RLS policies for all tables
- [ ] Migration: `CHECK` constraints on `ledger_entries` and `expense_shares` (exactly one of user/contact)
- [ ] Test: insert test rows, verify constraints fire correctly
- [ ] Test: verify RLS blocks unauthorised reads

**Exit criteria**: All migrations applied cleanly, constraints verified, RLS tested.

---

## Phase 3 — Authentication

**Goal**: User can sign up and log in with phone + OTP. User row created on first login.

**Parallel tracks**:

**Track A — Backend**
- [ ] Configure Supabase Auth phone provider with Twilio (for production); use Supabase phone testing with hardcoded OTPs during development
- [ ] Implement `on-user-signup` Edge Function hook:
  - Normalise phone number to E.164
  - Create `users` row
  - Find any `user_contacts` with matching phone → set `linked_user_id`
- [ ] Test OTP send + verify flow end to end

**Track B — Flutter**
- [ ] Phone entry screen (with country code picker, validation)
- [ ] OTP entry screen (6-digit input, auto-submit, resend timer)
- [ ] Onboarding screen (name entry — first login only)
- [ ] Welcome screen (full orange `#FF850F` background, logo, "Welcome [name]", auto-transitions to home after 1.5s)
- [ ] Auth state management via Riverpod
- [ ] Persist session via Flutter Secure Storage
- [ ] Route guard: unauthenticated → `/auth/phone`; authenticated but no name → `/auth/onboarding`

**Exit criteria**: Full sign-up and login flow works on device. First-time users go phone → OTP → name → welcome → home. Session persists across app restarts.

---

## Phase 4 — Contacts

**Goal**: User can add contacts (name-only or with phone), view them, and link them to registered users.

**Parallel tracks**:

**Track A — Backend**
- [ ] `link-contact` Edge Function (manual link + auto-link on signup)
- [ ] RLS policies for `user_contacts`

**Track B — Flutter**
- [ ] Add contact screen (name + optional phone)
- [ ] Contact list view
- [ ] Contact detail screen (name edit, balance preview)
- [ ] Link contact flow (search by phone/name for existing users)
- [ ] `ContactsRepository` + Riverpod provider

**Exit criteria**: Can add a name-only contact and a phone-number contact. Linking works correctly.

---

## Phase 5 — Expense Core

**Goal**: User can create, view, and edit expenses with all three split types.

**Parallel tracks**:

**Track A — Backend**
- [x] `create-expense` Edge Function:
  - Validate split (amounts/percentages sum to total within rounding tolerance)
  - Atomic write: expense + expense_shares + ledger_entries
  - Trigger `user_pair_summaries` update
- [x] `edit-expense` Edge Function (reversal + correction)
- [x] `delete-expense` Edge Function (soft delete + reversal entries)
- [ ] Migration 004: add 'shares' to `split_type` CHECK constraint (remove 'equal')

**Track B — Flutter**
- [x] Add expense screen — two-screen flow:
  - Screen 1: amount input, title, who paid (participant selector)
  - Screen 2: split mode selector + inputs (percentage/amount), tag selector (optional), notes button + receipt button at bottom (Splitwise-style)
  - Unbalanced split prompt ("assign remainder to yourself?") on Screen 2
- [x] Expense detail screen (read view)
- [x] Edit expense screen (same two-screen flow, pre-filled)
- [x] `ExpenseRepository` + Riverpod provider
- [ ] **Fix**: Percentage split — compute `share_amount = total × (pct / 100)`; show calculated ₹ below each input
- [ ] **Fix**: Collapse "Equal" mode — replace with Percentage pre-filled to equal values; remove separate Equal tab
- [ ] **Add**: Shares split mode — per-participant weight input; show calculated ₹ (weight / sum × total) below each
- [ ] **Add**: Tag autocomplete — query existing tags on keystroke, show suggestion list, create new on novel input

**Exit criteria**: Can create an expense with all three split types (percentage, amount, shares). Percentage mode shows calculated rupee amounts. Equal is pre-filled percentage, not a separate mode. Tag autocomplete works. Edit and delete work. Ledger entries are correct.

---

## Phase 6 — Home Screen, Ledger Tab & Balances

**Goal**: Home screen and ledger tab show correct data. Person detail shows full history.

**Parallel tracks**:

**Track A — Backend**
- [ ] Balance computation query (registered user pairs + contact pairs)
- [ ] Home screen data endpoint: all people (max 8) + all tags with outstanding balance + oldest unsettled date
- [ ] Person detail endpoint: all ledger entries between two parties
- [ ] Ledger tab endpoint: all ledger entries for logged-in user, grouped by date, filterable by person and tag

**Track B — Flutter**
- [x] Home screen:
  - Swipeable summary cards (net / you owe / owed to you) — orange background, white text
  - People section: balance tiles with tap → person detail
  - Tags section: balance tiles per tag with outstanding net balance
  - Pull to refresh
  - "All settled up" empty state
- [x] Ledger screen:
  - Full transaction history grouped by date
  - Tap entry → expense detail (when entry has an associated expense)
  - [ ] Filter bar: by person, by tag (deferred to later)
- [x] Person detail screen:
  - Balance header (positive/negative label, amount in black)
  - Ledger history with that person, grouped by date
  - Tap entry → expense detail
  - Pull to refresh
- [x] `HomeProvider` + `LedgerRepository` + `LedgerProvider`
- [x] Provider invalidation: `homeDataProvider` and `ledgerEntriesProvider` invalidated after createExpense and deleteExpense
- [x] **Fix**: `fetchEntriesForContact` queries both contact-ID and user-ID paths — required when a contact has registered (`linked_user_id` set) so that pre-registration entries (contact-ID columns) and post-registration entries (user-ID columns) are both shown in person detail
- [ ] Supabase Realtime subscription on `ledger_entries` → refresh home data on new entry (deferred to Phase 9 / polish)
- [ ] Offline: cached balances with "last updated" indicator (deferred to Phase 10)
- [ ] Max 8 people shown by default with "show all" inline expand (deferred to Phase 10 / polish)

**Exit criteria**: Home screen and ledger tab show correct data. Balances refresh after adding or deleting an expense. Realtime update fires when another user adds an expense. Offline mode shows cached data.

---

## Phase 6.5 — Expense Creation Polish (deferred from Phase 5/6)

These items were intentionally deferred to avoid blocking Phase 6 progress.

- [ ] Inline "Create new contact" option inside the Split With multi-picker sheet — so users can add a new contact without leaving the add-expense flow
- [ ] Inline "Create new contact" option inside the Paid By single-picker sheet — same, for the payer picker
- [ ] New contacts created inline must appear in both pickers immediately (shared contacts state)
- [ ] Max 8 people / tags on home screen with "show all" inline expand
- [ ] Ledger tab filter bar: by person, by tag

**Note**: The pickers are in `add_expense_screen.dart` (`_SinglePickerSheet`, `_MultiPickerSheet`). New contacts should be created via the existing `ContactsRepository.add()` call and the `contactsProvider` invalidated so both pickers reflect the new contact.

---

## Phase 7 — Settlement

**Goal**: User can record settlements and write-offs from three entry points.

**Parallel tracks**:

**Track A — Backend**
- [ ] `record-settlement` Edge Function:
  - Accepts: from, to, amount, type (settlement | write_off), optional note
  - Validates: calling user must be one of the parties
  - Writes ledger entry + updates `user_pair_summaries`

**Track B — Flutter**
- [ ] Record settlement screen (amount input, note, type toggle settlement/write-off)
- [ ] Entry from expense detail (pre-fills that expense's share amount)
- [ ] Entry from person detail (pre-fills total balance)
- [ ] Entry from tag detail (pre-fills tag balance)
- [ ] Confirmation step before writing
- [ ] `SettlementRepository` + provider

**Exit criteria**: All three entry points work. Settlement reduces balance correctly. Write-off displayed distinctly in history.

---

## Phase 8 — Tags & Simplified Settlement

**Goal**: Expenses can be tagged. Tag view shows expenses and simplified settlement suggestion.

**Track A — Backend** *(can start after Phase 6)*
- [ ] `suggest-settlement` Edge Function (minimum cash flow algorithm)
- [ ] `confirm-settlement` Edge Function (write suggested settlements atomically)

**Track B — Flutter** *(requires Phase 7 complete — tag-level settlement UX depends on completed settlement flows and history patterns)*
- [ ] Tag creation (inline during expense add)
- [ ] Tag detail screen:
  - Expense list filtered by tag
  - Member balances within tag (pro-rated tag contributions per person)
  - **Individual settle-up**: tap a member → record-settlement screen pre-filled with their tag-context balance (their pro-rated contribution to this tag)
  - Simplified settlement suggestion card (minimum-transaction suggestion for the whole tag)
  - "Confirm & settle" flow for the suggestion
- [ ] Tags section on home screen
- [ ] `TagsRepository` + provider
- [ ] **Fix**: `computeTagBalances` — replace raw entry sum with per-person pro-rated computation:
  - For each person: `tag_contribution = gross_tag_amount × (net_balance / gross_total)`
  - Ensures tag balances go to zero when a person is fully settled
  - Partial settlements distribute proportionally across all that person's tags
  - See TECH_SPEC "Tag Balance Computation" for full algorithm

**Exit criteria**: Tagging works. Simplified settlement suggestion is correct for multi-person scenarios. Confirmation writes correct ledger entries. Tag balances on home screen reflect settlements (zero when fully settled, proportionally reduced otherwise).

---

## Phase 9 — Invites & Push Notifications

**Goal**: User can invite contacts via share sheet. Push notifications fire on new expenses.

**Parallel tracks**:

**Track A — Backend**
- [ ] `invite` Edge Function (generate invite URL with referrer metadata)
- [ ] `register-push-token` Edge Function
- [ ] Push notification trigger on `ledger_entries` insert (notify `to_user_id`)

**Track B — Flutter**
- [ ] Share invite button (native share sheet via `share_plus`)
- [ ] Deep link handling for invite URLs (GoRouter)
- [ ] Push notification registration on app start
- [ ] Notification tap → navigate to relevant expense or person

**Exit criteria**: Invite link opens app store (or app if installed). Push notification fires when a new expense is added that involves you.

---

## Phase 10 — Polish & Launch Prep

- [ ] Immutable ledger history: all entries are permanent in the UI
  - Edited expenses: show original row (struck through) + corrected row, with an "edited" chip
  - Deleted expenses: show original row (struck through) at ₹0 with a "deleted" label
  - Group original + reversal + correction entries visually under the same expense
  - Verify that soft-deleted expenses still return their title via the `expenses(title)` join so struck-through rows are labelled correctly
- [ ] Error states: empty home screen, failed loads, network errors
- [ ] Loading skeletons on home screen and lists
- [ ] Haptic feedback on key actions (settle, add expense)
- [ ] Input validation and helpful error messages throughout
- [ ] App icon and splash screen
- [ ] Account screen: profile edit, notification preferences, dark/light mode toggle, app version
- [ ] Import contacts from phone (built last in V1)
- [ ] Nightly consistency check job for `user_pair_summaries`
- [ ] End-to-end test: full flow from signup → add expense → split → settle
- [ ] App Store / Play Store submission prep (screenshots, description, privacy policy)

---

## Dependency Map

```
Phase 1 (Setup)
  └── Phase 2 (Schema)
        └── Phase 3 (Auth)
              ├── Phase 4 (Contacts)
              │     └── Phase 5 (Expenses)
              │           └── Phase 6 (Home + Balances)
              │                 ├── Phase 8 Track A — Backend (suggest/confirm functions)
              │                 └── Phase 7 (Settlement)
              │                       └── Phase 8 Track B — Flutter (UI depends on completed settlement UX patterns)
              └── Phase 9 (Invites + Push) ← can start after Phase 3
Phase 10 (Polish) ← after all above complete
```
