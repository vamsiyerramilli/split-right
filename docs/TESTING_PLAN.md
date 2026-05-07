# SplitRight — Testing Plan

## Overview

This document is the working reference for testing SplitRight across all layers: unit, widget, repository integration, Edge Function, database, and end-to-end. It maps directly to the execution phases in `EXECUTION_PLAN.md` so that tests are introduced alongside the code they cover.

---

## 1. Testing Philosophy

### What gets tested at each layer and why

| Layer | What it proves | Why it matters |
|---|---|---|
| Unit (Dart models + utils) | Serialization is correct; utility logic is deterministic | Models are the contract between backend and UI; bugs here corrupt every screen |
| Unit (Riverpod providers) | Business logic is correct independent of network | Providers orchestrate state — fast, isolated tests catch regressions without a live DB |
| Repository integration | Each Supabase call round-trips correctly | Real auth tokens, real RLS, real triggers — mocks cannot catch misconfigured policies |
| Edge Function (Deno) | Each function enforces its invariants | Atomic writes, participant validation, reversal logic — the most business-critical code |
| Database (RLS + triggers) | Data is isolated per user; denormalised state stays consistent | A broken RLS policy is a data breach; a broken trigger corrupts every home screen balance |
| Widget | UI components render correctly with varied data | Catches layout regressions before device testing |
| E2E (integration_test) | Critical journeys work end-to-end on a real device | The only layer that proves GoRouter, Riverpod, Supabase, and the device all work together |

### What is explicitly NOT tested

- **Supabase internals** (Auth OTP delivery, Postgres query planner, Realtime broker) — these are third-party infrastructure.
- **Flutter framework itself** (widget rendering engine, gesture detection) — covered by the Flutter SDK team.
- **Expo push delivery** — not in scope; only the token registration and the trigger HTTP call are tested.
- **OS-level features** (share sheet, native contacts permission dialog) — tested manually during polish.
- **App Store / Play Store submission flows** — manual.

### Test ownership by phase

Each phase is responsible for shipping tests alongside its implementation. The per-phase checklist in Section 6 specifies exactly which categories land with which phase.

---

## 2. Test Layers

### 2a. Unit Tests (Flutter/Dart — `test/`)

**Runner**: `flutter test`

**Mocking**: `mocktail` for repositories injected into providers.

**Structure**:

```
test/
  models/
    user_test.dart
    contact_test.dart
    expense_test.dart
    expense_share_test.dart
    ledger_entry_test.dart
    tag_test.dart
    balance_summary_test.dart
  utils/
    currency_test.dart
    phone_test.dart
    date_test.dart
  providers/
    auth_provider_test.dart
    home_provider_test.dart
    expense_provider_test.dart
    contact_provider_test.dart
    settlement_provider_test.dart
    ledger_provider_test.dart
    tags_provider_test.dart
```

#### Model serialization tests

Every model class must have a corresponding `_test.dart` covering:

1. **`fromJson` round-trip** — parse a fixture JSON map and assert every field.
2. **`toJson` round-trip** — construct a model instance and assert the resulting map.
3. **Nullable fields** — parse with each nullable field absent (null case) and present.
4. **Type coercion** — `numeric(12,2)` from Postgres arrives as a Dart `String`; assert it is parsed to the correct `double` or `Decimal`.

Example for `expense_test.dart`:

```dart
test('fromJson parses all fields correctly', () {
  final json = {
    'id': 'uuid-1',
    'paid_by_user_id': 'uuid-2',   // nullable — null when contact paid
    'paid_by_contact_id': null,
    'title': 'Dinner',
    'total_amount': '1200.00',
    'currency': 'INR',
    'split_type': 'percentage',
    'tag_id': null,
    'expense_date': '2025-05-01',
    'receipt_url': null,
    'notes': null,
    'created_by_user_id': 'uuid-2',
    'created_at': '2025-05-01T18:00:00Z',
    'updated_at': '2025-05-01T18:00:00Z',
  };
  final expense = Expense.fromJson(json);
  expect(expense.title, 'Dinner');
  expect(expense.totalAmount, 1200.00);
  expect(expense.splitType, 'percentage');
  expect(expense.paidByUserId, 'uuid-2');
  expect(expense.paidByContactId, isNull);
  expect(expense.tagId, isNull);
});

test('fromJson handles contact payer', () {
  final json = {
    'id': 'uuid-1',
    'paid_by_user_id': null,
    'paid_by_contact_id': 'contact-uuid-1',
    'title': 'Groceries',
    // ...remaining fields
  };
  final expense = Expense.fromJson(json);
  expect(expense.paidByUserId, isNull);
  expect(expense.paidByContactId, 'contact-uuid-1');
});
```

#### Utility function tests (`test/utils/`)

**`currency_test.dart`**:
- `formatInr(1200)` → `'₹1,200'`
- `formatInr(1200.50)` → `'₹1,200.50'`
- `formatInr(0)` → `'₹0'`
- `formatInr(10000000)` → `'₹1,00,00,000'` (Indian numbering)
- Negative values throw or are handled explicitly — assert the chosen behaviour.

**`phone_test.dart`**:
- `normaliseToE164('9876543210', 'IN')` → `'+919876543210'`
- `normaliseToE164('+919876543210', 'IN')` → `'+919876543210'` (idempotent)
- `normaliseToE164('09876543210', 'IN')` → `'+919876543210'` (strip leading 0)
- Invalid number → throws `InvalidPhoneException`.
- `formatForDisplay('+919876543210')` → `'+91 98765 43210'`.

**`date_test.dart`**:
- `daysAgo(DateTime.now().subtract(Duration(days: 3)))` → `'3 days ago'`
- `daysAgo(DateTime.now())` → `'Today'`
- `daysAgo(DateTime.now().subtract(Duration(days: 1)))` → `'Yesterday'`
- `formatExpenseDate(DateTime(2025, 5, 1))` → `'1 May 2025'`

#### Riverpod provider tests (`test/providers/`)

Each provider test uses `ProviderContainer` with overrides to inject mock repositories via `mocktail`.

**`home_provider_test.dart`**:
- Returns list of balance summaries from mock `LedgerRepository`.
- Returns empty list when repository returns empty.
- Propagates `AsyncError` when repository throws.
- Triggers a refresh when `invalidate()` is called.

**`expense_provider_test.dart`**:
- `createExpense` calls `ExpenseRepository.create()` with correct arguments.
- `deleteExpense` calls `ExpenseRepository.delete()` and invalidates the expense list provider.
- Edit flow: calls `ExpenseRepository.edit()`, not `create()`.
- Split validation: provider rejects a split where amounts do not sum to total within `₹0.01`.

**`settlement_provider_test.dart`**:
- `recordSettlement` calls `SettlementRepository.record()`.
- Write-off path calls with `type: 'write_off'`.
- Amount exceeding outstanding balance is rejected before hitting the repository.

**`contact_provider_test.dart`**:
- Adding a name-only contact calls `ContactsRepository.add()` with `phoneNumber: null`.
- Display name resolution: when `linkedUserId` is set, returns `users.name`; otherwise returns `displayName`.

---

### 2b. Repository Integration Tests

**Runner**: `flutter test` with a real Supabase test project (separate project or local `supabase start`).

**Location**: `test/repositories/` — these tests are tagged `@Tags(['integration'])` so they can be excluded from the fast CI gate.

**Requirements**:
- A `.env.test` file (gitignored) containing `SUPABASE_TEST_URL` and `SUPABASE_TEST_ANON_KEY`.
- A seed script `supabase/seed.sql` applied before each test run.
- Each test creates its own data under a freshly signed-in test user, then cleans up via `supabase db reset` or a `TRUNCATE` in `tearDownAll`.

**Test files and coverage**:

```
test/repositories/
  auth_repository_test.dart
  contacts_repository_test.dart
  expenses_repository_test.dart
  ledger_repository_test.dart
  tags_repository_test.dart
  settlement_repository_test.dart
```

**`auth_repository_test.dart`**:
- `signInWithPhone` initiates an OTP request (assert no exception; cannot assert SMS delivery).
- `verifyOtp` with a valid test token creates a session.
- `signOut` clears the session; subsequent authenticated calls return `401`.
- `currentUser` returns null when not signed in.

**`contacts_repository_test.dart`**:
- Add a name-only contact → row exists with `linked_user_id = null`.
- Add a contact with phone → row exists with correct phone.
- Fetch contacts returns only rows owned by the signed-in user (RLS validation).
- Update display name → row reflects new name.

**`expenses_repository_test.dart`**:
- `fetchExpense(id)` returns the expense for a participant.
- `fetchExpense(id)` returns `null` or throws for a non-participant (RLS).
- `listExpensesByTag(tagId)` returns only non-deleted expenses for that tag.

**`ledger_repository_test.dart`**:
- `listEntriesForUser()` returns entries where the user appears in any of the four participant columns.
- `listEntriesForPair(userA, userB)` returns only entries between those two users.
- Entries are ordered by `recorded_at DESC`.

**`tags_repository_test.dart`**:
- Create a tag → row exists with correct `created_by_user_id`.
- Duplicate tag name (same case) → unique constraint violation.
- Duplicate tag name (different case, same creator) → unique constraint violation (case-insensitive).
- Different creator can use the same tag name.

**`settlement_repository_test.dart`**:
- Settlement ledger entry is readable by both parties.
- Settlement ledger entry is NOT readable by a third user (RLS).

---

### 2c. Edge Function Tests (Deno — `supabase/functions/*/index.test.ts`)

**Runner**: `deno test` (or `supabase functions test` once Supabase CLI supports it).

**Pattern**: Each function's test file imports the handler, calls it with a constructed `Request`, and asserts the `Response`.

**Auth setup for tests**: Tests run with a service role key for setup/teardown, but call the function under test with a user JWT to simulate real auth.

---

#### `create-expense`

**Happy paths**:
- Equal split across 3 participants → 2 `expense_split` ledger entries (payer excluded), 1 `expenses` row, 3 `expense_shares` rows.
- Percentage split → `share_percentage` populated on `expense_shares`; `share_amount` computed correctly.
- Amount split → `share_amount` matches the supplied values.
- Expense with no tag → `tag_id` is null.
- Expense with tag → `tag_id` set correctly.

**Error cases**:
- Split amounts do not sum to `total_amount` (beyond `₹0.01` tolerance) → `400` with `split_validation_error`.
- `paid_by_user_id` is not a participant in the split → `400`.
- `total_amount ≤ 0` → `400`.
- Missing required field (`title`, `total_amount`) → `400`.

**Auth edge cases**:
- No `Authorization` header → `401`.
- JWT for a user not in the participants list → `403`.

---

#### `edit-expense`

**Happy paths**:
- Edit title only → reversal entries written for original shares, new identical shares + entries written, `expenses.title` updated.
- Edit amount → original `expense_split` entries reversed, new entries at new amounts, `user_pair_summaries` updated.
- Edit split type (equal → amount) → correct new shares.

**Error cases**:
- Attempt to change `paid_by_user_id` → `400`.
- `expense_id` does not exist → `404`.
- Expense is soft-deleted → `404`.

**Auth edge cases**:
- Non-participant attempts edit → `403`.
- Caller is a participant (not the creator) — assert whether edit is permitted per business rules; document the decision.

---

#### `delete-expense`

**Happy paths**:
- Soft delete: `expenses.deleted_at` set, `expense_reversal` entries written for each original `expense_split` entry, `user_pair_summaries` updated.
- Balance after delete is zero (expense had one non-payer; verify the reversal cancels the original).

**Error cases**:
- `expense_id` does not exist → `404`.
- Already deleted expense → `409` or `404` (document which).

**Auth edge cases**:
- Non-participant → `403`.
- No `Authorization` header → `401`.

---

#### `record-settlement`

**Happy paths**:
- Settlement: `ledger_entry` written with `entry_type = 'settlement'`, balance reduced by `amount`.
- Write-off: `ledger_entry` written with `entry_type = 'write_off'`, balance reduced, `note` stored.
- Partial settlement: balance reduces by the partial amount, not zeroed.

**Error cases**:
- `amount ≤ 0` → `400`.
- Amount exceeds outstanding balance → `400`.
- `from` and `to` are the same person → `400`.
- Neither participant is the calling user → `403`.

**Auth edge cases**:
- No `Authorization` header → `401`.
- Third-party user (not `from` or `to`) → `403`.

---

#### `suggest-settlement`

**Happy paths**:
- A owes B ₹200, B owes C ₹100, C owes A ₹50 → suggested: A pays B ₹100, A pays C ₹50 (the PRD example — exactly 2 transactions).
- Single pair: A owes B ₹300 → A pays B ₹300 (1 transaction).
- Balanced tag (all debts settled) → empty suggestion list.
- Suggestion is read-only: no rows written.

**Error cases**:
- `tag_id` does not exist → `404`.
- Tag exists but calling user is not a participant in any of its expenses → `403`.

---

#### `confirm-settlement`

**Happy paths**:
- Takes suggested transaction list, writes all `settlement` ledger entries in one Postgres transaction.
- All `user_pair_summaries` for affected pairs updated.
- If suggestion list is empty, no rows written, returns `200`.

**Error cases**:
- One or more suggested participants not found → `422`.
- Calling user is not a participant in any suggested transaction → `403`.
- Partial confirm (subset of transactions) → assert whether supported; document the decision.

---

#### `link-contact`

**Happy paths**:
- Manual link: `user_contacts.linked_user_id` set to the target user's UUID.
- Auto-link (called from `on-user-signup`): all `user_contacts` with matching phone get `linked_user_id` set.

**Error cases**:
- `contact_id` does not belong to calling user → `403`.
- Target user not found → `404`.
- `contact_id` already linked → `409` or idempotent update; document the decision.

---

#### `on-user-signup`

**Happy paths**:
- New signup: `users` row created with normalised phone.
- Phone matches existing `user_contacts` row: `linked_user_id` set on all matches.
- Phone with leading zero or country code variants all normalise to the same E.164.

**Error cases**:
- Malformed phone number → signup fails gracefully (does not create a malformed `users` row).
- Duplicate phone (race condition) → constraint violation handled.

**Auth edge cases**:
- This is an auth hook; it fires server-side. Test that it uses the service role correctly and does not expose data via a user-callable endpoint.

---

#### `invite`

**Happy paths**:
- Returns a URL containing the referrer user ID encoded in the path or query string.
- URL is well-formed.

**Error cases**:
- No `Authorization` header → `401`.

---

#### `register-push-token`

**Happy paths**:
- New token: row inserted in `push_tokens`.
- Same token re-registered: upsert does not create duplicate (assert row count = 1).
- Different platform tokens for same user: both rows exist.

**Error cases**:
- Missing `token` or `platform` → `400`.
- Invalid `platform` value → `400`.
- No `Authorization` header → `401`.

---

### 2d. Database Tests (pgTAP or plain SQL assertions)

**Runner**: pgTAP via `supabase db test` (requires `pgTAP` extension enabled on the test project), or plain SQL assertions run via the Supabase CLI.

**Location**: `supabase/tests/`

```
supabase/tests/
  rls_test.sql
  trigger_test.sql
  constraint_test.sql
```

#### RLS policy tests (`rls_test.sql`)

Run each assertion as a specific `auth.uid()` by setting `SET LOCAL role = authenticated; SET LOCAL request.jwt.claims = '...'`.

**`users` table**:
- User A can `SELECT` their own row.
- User A cannot `SELECT` User B's row.
- User A can `UPDATE` their own `name` and `avatar_url`.
- User A cannot `UPDATE` User B's row.

**`user_contacts` table**:
- User A can `SELECT` contacts where `owner_user_id = A`.
- User A cannot `SELECT` contacts where `owner_user_id = B`.
- User A can `INSERT` a contact with `owner_user_id = A`.
- User A cannot `INSERT` a contact with `owner_user_id = B`.

**`expenses` table** (read-only for clients — writes go through Edge Functions):
- User A can read an expense where they are `paid_by_user_id`.
- User A can read an expense where they appear in `expense_shares`.
- User A cannot read an expense where they have no involvement.

**`ledger_entries` table**:
- User A can read entries where `from_user_id = A`.
- User A can read entries where `to_user_id = A`.
- User A can read entries involving their contacts (via `from_contact_id` / `to_contact_id` resolved through `linked_user_id`).
- User A cannot read entries between Users B and C.
- Direct client `INSERT` is blocked (all writes via Edge Functions).

**`user_pair_summaries` table**:
- User A can read rows where `user_a_id = A` or `user_b_id = A`.
- User A cannot read rows between Users B and C.

**`tags` table**:
- User A can read tags on expenses they participate in.
- User A cannot read tags on expenses they have no involvement in.
- User A can create a tag with `created_by_user_id = A`.
- User A cannot create a tag with `created_by_user_id = B`.

#### Trigger tests (`trigger_test.sql`)

Test the `user_pair_summaries` update trigger on `ledger_entries` insert.

```sql
-- Setup: two users A and B
-- Insert a ledger entry: A owes B ₹500
INSERT INTO ledger_entries (from_user_id, to_user_id, amount, entry_type, ...)
VALUES (:'user_a', :'user_b', 500.00, 'expense_split', ...);

-- Assert: user_pair_summaries has a row with net_balance = 500.00
SELECT ok(
  (SELECT net_balance FROM user_pair_summaries
   WHERE user_a_id = LEAST(:'user_a', :'user_b')
     AND user_b_id = GREATEST(:'user_a', :'user_b')) = 500.00,
  'net_balance should be 500.00 after expense_split insert'
);

-- Insert a settlement entry: A pays B ₹200
INSERT INTO ledger_entries (..., amount, entry_type)
VALUES (:'user_b', :'user_a', 200.00, 'settlement', ...);

-- Assert: net_balance reduced to 300.00
SELECT ok(
  (SELECT net_balance FROM user_pair_summaries ...) = 300.00,
  'net_balance should be 300.00 after partial settlement'
);

-- Insert a reversal entry: reversal of the original ₹500
INSERT INTO ledger_entries (..., amount, entry_type)
VALUES (:'user_b', :'user_a', 500.00, 'expense_reversal', ...);

-- Assert: net_balance is now -200.00 (B owes A ₹200 due to overpayment scenario)
-- Or assert zero if your reversal logic also cancels the settlement — test the real behaviour.
```

Additional trigger tests:
- Canonical ordering: regardless of which user is A or B in the ledger entry, `user_a_id` is always the lesser UUID.
- Trigger fires correctly on write-off entries.
- Trigger updates `last_activity_at` on every insert.
- Trigger updates `oldest_unsettled_date` when first unsettled expense is added.

#### Constraint tests (`constraint_test.sql`)

**`expense_shares` dual FK**:
```sql
-- Attempt to insert with both user_id and contact_id set → should fail CHECK
INSERT INTO expense_shares (expense_id, user_id, contact_id, share_amount)
VALUES ('exp-uuid', 'user-uuid', 'contact-uuid', 100.00);
-- Assert: raises exception
```

- Insert with both `user_id` and `contact_id` → CHECK constraint violation.
- Insert with neither `user_id` nor `contact_id` → CHECK constraint violation.
- Insert with only `user_id` → succeeds.
- Insert with only `contact_id` → succeeds.

**`ledger_entries` dual FK**:
- Same four cases for `from_user_id`/`from_contact_id` and `to_user_id`/`to_contact_id`.
- `from` and `to` resolving to the same person → CHECK constraint violation.

**`tags` case-insensitive uniqueness**:
```sql
INSERT INTO tags (name, created_by_user_id) VALUES ('Goa Trip', :'user_a');
INSERT INTO tags (name, created_by_user_id) VALUES ('goa trip', :'user_a');
-- Assert: unique constraint violation on second insert
INSERT INTO tags (name, created_by_user_id) VALUES ('Goa Trip', :'user_b');
-- Assert: succeeds (different creator)
```

**`push_tokens` uniqueness**:
- Insert same `(user_id, token)` twice → upsert resolves without duplicate.

---

### 2e. Widget Tests (Flutter — `test/widgets/`)

**Runner**: `flutter test`

**Pattern**: Use `WidgetTester` with `pumpWidget`, provide required `Riverpod` overrides via `ProviderScope`, and assert rendered text and widget existence.

```
test/widgets/
  balance_tile_test.dart
  expense_tile_test.dart
  split_selector_test.dart
  amount_input_test.dart
  summary_card_test.dart
  ledger_entry_tile_test.dart
```

#### `balance_tile_test.dart`

- Renders name and amount correctly when balance is positive (user owes).
- Renders name and amount correctly when balance is negative (user is owed).
- Amount is displayed in `₹` format with correct sign indicator.
- Days since due is rendered when `oldest_unsettled_date` is set.
- "Settled" or empty state renders when balance is zero.

#### `expense_tile_test.dart`

- Renders title, amount, and date.
- Renders payer name correctly.
- Renders tag chip when tag is present; no chip when tag is null.
- Renders "You paid" vs "[Name] paid" based on who the current user is.
- Soft-deleted expense — assert tile is not rendered (if the list filters these out at the provider level, test that the provider filters correctly instead).

#### `split_selector_test.dart`

- Three mode buttons render: Equal, Percentage, Amount.
- Tapping "Percentage" switches the input mode; text fields show `%` suffix.
- Tapping "Amount" switches the input mode; text fields show `₹` prefix.
- In Equal mode: no input fields rendered for individual shares.
- Validation: in Amount mode, entering values that don't sum to total shows an error.
- Remainder prompt: when amounts don't sum, the "Assign remaining ₹X to yourself?" prompt appears.

#### `amount_input_test.dart`

- Renders a `₹` prefix.
- Accepts numeric input.
- Rejects non-numeric input (or filters it).
- Displays formatted value on focus loss.
- Shows validation error when value is zero or negative.

#### `summary_card_test.dart`

- Three cards are present in the `PageView`.
- Card 1 shows net balance.
- Card 2 shows total you owe.
- Card 3 shows total owed to you.
- All amounts formatted as `₹X,XXX`.
- Swiping to card 2 shows the correct value.

---

### 2f. Integration / E2E Tests (Flutter `integration_test/`)

**Runner**: `flutter test integration_test/` on a connected device or simulator.

**Backend**: A dedicated Supabase test project (separate from production). Credentials in `.env.test`.

**Location**: `integration_test/`

```
integration_test/
  auth_flow_test.dart
  expense_flow_test.dart
  edit_expense_test.dart
  settlement_flow_test.dart
  invite_flow_test.dart
```

#### Journey 1: Sign up with phone → OTP → onboarding (`auth_flow_test.dart`)

1. App launches to phone entry screen.
2. Enter a test phone number → tap "Send OTP".
3. Enter the test OTP (pre-seeded in test Supabase project via Auth test helpers) → tap "Verify".
4. Name entry screen appears → enter "Test User" → tap "Continue".
5. Welcome screen appears (orange background, "Welcome, Test User") → auto-transitions after 1.5 s.
6. Home screen appears.
7. Kill and relaunch app → home screen loads directly (session persisted).

#### Journey 2: Add contact → add expense → see balance (`expense_flow_test.dart`)

1. Sign in as User A (pre-seeded test account).
2. Navigate to contacts → add a contact "Ravi" (name-only).
3. Tap FAB → Add expense.
4. Screen 1: enter ₹600, title "Dinner", payer = User A.
5. Screen 2: split type = Equal, participants = User A + Ravi → Save.
6. Navigate to home.
7. Assert: "Ravi" appears in people section with balance "₹300".
8. Assert: no tag tile shown (expense has no tag).

#### Journey 3: Edit expense → verify reversal reflected in balance (`edit_expense_test.dart`)

1. Sign in as User A; Ravi contact and a ₹600 equal-split expense exist (seeded).
2. Navigate to expense detail → tap Edit.
3. Change total amount to ₹900 → Save.
4. Navigate to home.
5. Assert: Ravi's balance is now ₹450 (not ₹300).
6. Assert: ledger tab shows the original `expense_split` entries, the `expense_reversal` entries, and the new `expense_split` entries.

#### Journey 4: Record settlement → balance clears (`settlement_flow_test.dart`)

1. Sign in as User A; Ravi contact and a ₹600 equal-split expense exist (seeded). Balance = ₹300.
2. Tap Ravi on home screen → person detail.
3. Tap "Settle up" → record settlement screen pre-fills ₹300.
4. Tap "Confirm settlement".
5. Navigate to home.
6. Assert: Ravi no longer appears in people section (balance is zero).
7. Navigate to ledger → filter by Ravi.
8. Assert: settlement entry appears as a distinct row with type "Settled".

#### Journey 5: Invite unregistered contact → they register → contact auto-links (`invite_flow_test.dart`)

1. Sign in as User A.
2. Add contact "Priya" with phone `+919876540001`.
3. Add a ₹500 expense split equally between User A and Priya.
4. Assert: Priya appears in home screen with balance ₹250 (via contact ledger).
5. Sign out; sign up as a new user with phone `+919876540001` (Priya's phone).
6. Complete onboarding → home screen.
7. Sign back in as User A.
8. Assert: Priya's contact now shows her registered name (from `users.name`) rather than the locally entered "Priya".
9. Assert: balance is still ₹250 (no ledger repointing needed; contact resolves via `linked_user_id`).

---

## 3. Test Tooling

| Tool | Version / Source | Purpose |
|---|---|---|
| `flutter_test` | bundled with Flutter SDK | Unit and widget tests |
| `integration_test` | `flutter/packages` (Flutter SDK) | E2E tests on device/simulator |
| `mocktail` | `pub.dev/packages/mocktail` | Mocking repositories in Riverpod provider tests |
| Deno test runner | `deno test` (built-in) | Edge Function unit tests |
| Supabase CLI | `brew install supabase/tap/supabase` | Local Supabase stack for integration tests |
| pgTAP | PostgreSQL extension | Pure SQL database assertions |
| `coverage` | `pub.dev/packages/coverage` | Flutter test coverage reports |

**Local Supabase setup for integration tests**:

```bash
# Start local Supabase stack (PostgreSQL + Auth + Edge Functions)
supabase start

# Apply migrations
supabase db reset

# Run repository integration tests against local stack
SUPABASE_TEST_URL=http://127.0.0.1:54321 \
SUPABASE_TEST_ANON_KEY=$(supabase status -o json | jq -r '.ANON_KEY') \
flutter test test/repositories/ --tags integration

# Serve Edge Functions locally for Deno tests
supabase functions serve --env-file .env.local
```

**Running Deno tests for a single function**:

```bash
deno test supabase/functions/create-expense/index.test.ts \
  --allow-net --allow-env
```

**Running pgTAP tests**:

```bash
supabase db test
```

---

## 4. CI Strategy

### Per-PR gate (fast — target: under 3 minutes)

Runs on every pull request. Must pass before merge.

```yaml
steps:
  - flutter analyze          # static analysis, zero warnings policy
  - flutter test test/models/ test/utils/ test/providers/ test/widgets/
    # unit + widget only — no network, no Supabase
```

Excluded from per-PR: repository integration tests, Edge Function tests, E2E tests (all require live infrastructure).

### Nightly / pre-merge gate (slow — target: under 15 minutes)

Runs nightly on `main` and optionally triggered manually before a major merge.

```yaml
steps:
  - supabase start           # spin up local stack
  - supabase db reset        # apply migrations + seed
  - flutter test test/repositories/ --tags integration
  - deno test supabase/functions/**/index.test.ts --allow-net --allow-env
  - supabase db test         # pgTAP
  - supabase stop
```

Alternatively, run against a dedicated remote test Supabase project (avoids Docker overhead on CI, but costs project credits):

```bash
SUPABASE_TEST_URL=${{ secrets.TEST_SUPABASE_URL }} \
SUPABASE_TEST_ANON_KEY=${{ secrets.TEST_SUPABASE_ANON_KEY }} \
flutter test test/repositories/ --tags integration
```

### Pre-release gate (device — target: under 30 minutes)

Runs before every App Store / Play Store submission. Requires a connected simulator or physical device in CI (e.g., `macos-latest` runner for iOS simulator).

```yaml
steps:
  - flutter test integration_test/ -d <device-id>
```

---

## 5. Test Data & Fixtures

### Dart factory helpers (`test/fixtures/`)

Each model has a factory helper that returns a valid instance with sensible defaults; individual tests override only the fields they care about.

```dart
// test/fixtures/expense_fixtures.dart
Expense makeExpense({
  String id = 'expense-uuid-1',
  String? paidByUserId = 'user-uuid-1',  // nullable — exactly one of paidByUserId/paidByContactId must be set
  String? paidByContactId,
  String title = 'Test Expense',
  double totalAmount = 600.00,
  String splitType = 'percentage',
  String? tagId,
  DateTime? expenseDate,
}) => Expense(
  id: id,
  paidByUserId: paidByUserId,
  paidByContactId: paidByContactId,
  title: title,
  totalAmount: totalAmount,
  currency: 'INR',
  splitType: splitType,
  tagId: tagId,
  expenseDate: expenseDate ?? DateTime(2025, 5, 1),
  createdByUserId: 'user-uuid-1',
  createdAt: DateTime(2025, 5, 1),
  updatedAt: DateTime(2025, 5, 1),
);
```

Note: `paidByUserId` and `paidByContactId` are mutually exclusive — exactly one must be non-null (matching the DB `num_nonnulls = 1` constraint). The default fixture sets `paidByUserId` and leaves `paidByContactId` null. To test a contact-payer expense, pass `paidByUserId: null, paidByContactId: 'contact-uuid-1'`.

Provide factory helpers for: `User`, `Contact`, `Expense`, `ExpenseShare`, `LedgerEntry`, `Tag`, `BalanceSummary`.

### Seed SQL script (`supabase/seed.sql`)

Applied by `supabase db reset` before integration and E2E tests. Contains:

```sql
-- Test users (passwords set via Auth admin API in test setup, not SQL)
-- UUIDs are fixed so tests can reference them as constants
INSERT INTO users (id, phone_number, name) VALUES
  ('00000000-0000-0000-0000-000000000001', '+919900000001', 'User Alpha'),
  ('00000000-0000-0000-0000-000000000002', '+919900000002', 'User Beta');

-- A contact owned by User Alpha (unregistered)
INSERT INTO user_contacts (id, owner_user_id, display_name, phone_number) VALUES
  ('00000000-0000-0000-0000-000000000010', '00000000-0000-0000-0000-000000000001',
   'Ravi', '+919900000099');

-- A tag
INSERT INTO tags (id, name, created_by_user_id) VALUES
  ('00000000-0000-0000-0000-000000000020', 'Goa Trip',
   '00000000-0000-0000-0000-000000000001');

-- An expense (equal split, User Alpha paid, User Beta is the other participant)
-- NOTE: ledger_entries are not seeded directly — they are created via Edge Functions
-- to ensure trigger and RLS correctness. Use the Edge Function test helpers or
-- call the HTTP API in test setup.
```

### Which tables need seeding per test category

| Test category | Tables seeded |
|---|---|
| Unit (model/utils/providers) | None — pure Dart, no DB |
| Widget tests | None — mocked data passed directly |
| Repository integration | `users`, `user_contacts`, `tags` (expenses via Edge Function calls in `setUp`) |
| Edge Function tests | `users`, `user_contacts`, `tags` (expenses via previous Edge Function call or direct DB insert with service role) |
| pgTAP / DB tests | `users`, `user_contacts`, `tags`, `expenses`, `expense_shares`, `ledger_entries` (direct inserts with service role to test trigger behaviour without going through Edge Functions) |
| E2E (integration_test) | All tables via `supabase db reset` + `seed.sql`; additional data created during the test journey itself |

---

## 6. Testing Checklist per Phase

### Phase 1 — Project Setup

- Unit: none yet (no models or logic to test).
- Tooling: add `flutter_test`, `mocktail`, `integration_test` to `pubspec.yaml` dev dependencies. Add `test/` directory structure. Add `supabase/tests/` directory. Configure `flutter test` in CI.

### Phase 2 — Database & Schema

- DB (pgTAP): CHECK constraints on `ledger_entries` and `expense_shares` (dual FK).
- DB (pgTAP): UNIQUE constraints (tags case-insensitivity, push_tokens).
- DB (pgTAP): `user_pair_summaries` trigger fires on `ledger_entries` insert and produces the correct `net_balance`.
- DB (pgTAP): RLS policies — all tables, minimum 2 assertions per policy (allowed + blocked).

### Phase 3 — Authentication

- Unit: `phone_test.dart` (normalisation, display format, error cases).
- Unit: `auth_provider_test.dart` (session present/absent, route guard logic).
- Unit: `user_test.dart` (fromJson/toJson).
- Edge Function: `on-user-signup` — phone normalisation, `users` row creation, `user_contacts` auto-link.
- Repository integration: `auth_repository_test.dart` (sign-in initiation, sign-out, `currentUser`).

### Phase 4 — Contacts

- Unit: `contact_test.dart` (fromJson/toJson, display name resolution logic).
- Unit: `contact_provider_test.dart` (add name-only, add with phone, display name resolution).
- Edge Function: `link-contact` — manual link, auto-link, non-owner rejection.
- Repository integration: `contacts_repository_test.dart` (add, fetch, RLS isolation).
- Widget: `balance_tile_test.dart` (name rendering, linked vs. unlinked display).

### Phase 5 — Expense Core

- Unit: `expense_test.dart`, `expense_share_test.dart` (fromJson/toJson, all nullable fields).
- Unit: `expense_provider_test.dart` (create, edit, delete, split validation).
- Unit: `currency_test.dart` (all formatting cases).
- Unit: `date_test.dart` (all display helpers).
- Edge Function: `create-expense` (all split types, happy + error + auth cases).
- Edge Function: `edit-expense` (reversal logic, constraint on `paid_by` change).
- Edge Function: `delete-expense` (soft delete + reversal, already-deleted case).
- Repository integration: `expenses_repository_test.dart` (fetch, list by tag, RLS).
- Widget: `expense_tile_test.dart`.
- Widget: `split_selector_test.dart`.
- Widget: `amount_input_test.dart`.

### Phase 6 — Home Screen, Ledger Tab & Balances

- Unit: `balance_summary_test.dart` (fromJson/toJson).
- Unit: `home_provider_test.dart` (balance list, empty state, error propagation).
- Unit: `ledger_provider_test.dart` (list entries, filter by person, filter by tag).
- Unit: `ledger_entry_test.dart` (fromJson/toJson, all `entry_type` values).
- Repository integration: `ledger_repository_test.dart` (list, pair filter, ordering).
- Widget: `summary_card_test.dart`.
- Widget: `ledger_entry_tile_test.dart`.

### Phase 7 — Settlement

- Unit: `settlement_provider_test.dart` (settlement, write-off, amount validation).
- Edge Function: `record-settlement` (settlement, write-off, partial, auth edge cases).
- Repository integration: `settlement_repository_test.dart` (entry visible to both parties, hidden from third user).
- E2E: Journey 4 — record settlement → balance clears.

### Phase 8 — Tags & Simplified Settlement

- Unit: `tag_test.dart` (fromJson/toJson).
- Unit: `tags_provider_test.dart` (create, list, tag on expense).
- Edge Function: `suggest-settlement` (PRD A→B→C→A example, single pair, balanced tag, auth cases).
- Edge Function: `confirm-settlement` (writes correct entries, non-participant rejection).
- Repository integration: `tags_repository_test.dart` (create, unique constraint, RLS).
- E2E: Journey 2 extended — add a tagged expense, navigate to tag detail, verify settlement suggestion shows A→B→C→A correctly.

### Phase 9 — Invites & Push Notifications

- Edge Function: `invite` (returns well-formed URL, auth required).
- Edge Function: `register-push-token` (insert, upsert idempotency, invalid platform).
- E2E: Journey 5 — invite flow and auto-link on signup.

### Phase 10 — Polish & Launch Prep

- E2E: Journey 1 — full sign-up flow.
- E2E: Journey 3 — edit expense + reversal reflected in balance.
- Run full suite; achieve zero failures before submission.
- Confirm `flutter analyze` has zero issues.
- Confirm coverage report (unit + widget) is generated and reviewed.
