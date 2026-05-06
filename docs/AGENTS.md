# SplitRight — Agent Delegation Plan

## Overview

Each agent is given a focused, self-contained task with clear inputs, outputs, and the exact context it needs. Agents within the same phase can be spun up in parallel.

---

## Phase 1 — Project Setup

### Agent 1A: Flutter Scaffold
**Can run in parallel with**: Agent 1B

**Task**: Initialise the Flutter app and set up the complete folder structure.

**Context to provide**:
- Package name: `com.splitright.app`
- Folder structure from TECH_SPEC.md → Flutter App Architecture section
- Dependencies needed: `supabase_flutter`, `flutter_riverpod`, `riverpod_annotation`, `go_router`, `shared_preferences`, `flutter_secure_storage`, `share_plus`, `image_picker`, `intl`, `phone_numbers_parser`

**Deliverable**: Runnable Flutter app with all folders, empty placeholder screens, and all dependencies installed.

---

### Agent 1B: Supabase CLI Setup
**Can run in parallel with**: Agent 1A

**Task**: Initialise Supabase CLI project structure and scaffold all Edge Functions as empty stubs.

**Context to provide**:
- List of 10 Edge Functions from TECH_SPEC.md
- Each function needs: correct file, basic Deno handler that returns 200, CORS headers

**Deliverable**: `supabase/` folder with `config.toml`, `functions/` with all 10 stubs, `.env.example`.

---

## Phase 2 — Database

### Agent 2A: Schema Migrations
**Depends on**: Phase 1 complete

**Task**: Write all SQL migration files for the complete schema.

**Context to provide**:
- Full schema from TECH_SPEC.md → Database Schema section
- All 8 tables with exact column types and constraints
- All indexes
- The CHECK constraints on `ledger_entries` and `expense_shares`

**Deliverable**: `supabase/migrations/001_initial_schema.sql`

---

### Agent 2B: Triggers & RLS
**Can run in parallel with**: Agent 2A (but apply after 2A)

**Task**: Write the Postgres trigger for `user_pair_summaries` and all RLS policies.

**Context to provide**:
- `user_pair_summaries` trigger logic from TECH_SPEC.md
- RLS policies section from TECH_SPEC.md
- Canonical user UUID ordering rule: `user_a_id < user_b_id`

**Deliverable**: `supabase/migrations/002_triggers_and_rls.sql`

---

## Phase 3 — Authentication

### Agent 3A: Auth Edge Function
**Depends on**: Phase 2 complete

**Task**: Implement the `on-user-signup` Edge Function.

**Context to provide**:
- Function must: normalise phone to E.164, insert into `users`, query `user_contacts` for matching phone, set `linked_user_id` on matches
- `users` table schema
- `user_contacts` table schema
- Use `libphonenumber-js` for normalisation

**Deliverable**: `supabase/functions/on-user-signup/index.ts` fully implemented.

---

### Agent 3B: Flutter Auth Screens
**Can run in parallel with**: Agent 3A

**Task**: Implement the complete auth flow in Flutter.

**Context to provide**:
- Design: background `#FFF8F0` (light) / `#1A1A1A` (dark), surface `#FFF8F0` (light) / `#2A2A2A` (dark), primary `#FF850F`, text `#1A1A1A` (light) / `#FFF8F0` (dark), SF Pro typography
- Phone entry screen + OTP screen: clean, minimal, single input per screen
- Onboarding flow (first login only): phone number → OTP → name entry → welcome screen → home
- `onboarding_screen.dart`: single name input, required before proceeding
- `welcome_screen.dart`: full `#FF850F` orange background, logo, app name, "Welcome, [name]" message — auto-transitions to home after 1.5 seconds, no interaction needed
- GoRouter routes: `/auth/phone`, `/auth/otp`, `/auth/onboarding`, `/auth/welcome`
- Auth state via Riverpod: `authStateProvider` watching `supabase.auth.onAuthStateChange`
- Session persistence via `flutter_secure_storage`
- Route guard: unauthenticated → `/auth/phone`; authenticated but no name → `/auth/onboarding`
- Welcome screen shown only once — after name is saved, never shown again

**Deliverable**: Working auth flow — phone → OTP → name → welcome → home. Session persists on restart.

---

## Phase 4 — Contacts

### Agent 4A: Contacts Backend
**Depends on**: Phase 3 complete

**Task**: Implement `link-contact` Edge Function.

**Context to provide**:
- Two flows: auto-link on signup (called from `on-user-signup`) and manual link (owner confirms match)
- Schema for `user_contacts`
- Validation: calling user must be `owner_user_id`

**Deliverable**: `supabase/functions/link-contact/index.ts`

---

### Agent 4B: Contacts Flutter
**Can run in parallel with**: Agent 4A

**Task**: Implement contacts UI and repository.

**Context to provide**:
- Design: background `#FFF8F0` (light) / `#1A1A1A` (dark), surface `#FFF8F0` (light) / `#2A2A2A` (dark), primary `#FF850F`, text `#1A1A1A` (light) / `#FFF8F0` (dark), SF Pro typography
- `ContactsRepository`: fetch contacts, add contact, update display_name, link contact
- Screens: `add_contact_screen.dart`, `contact_detail_screen.dart`
- `user_contacts` schema: `display_name` (nullable, owner-entered name for unregistered contacts)
- Display logic: show `users.name` if linked, else `display_name`; if neither, prompt for name

**Deliverable**: Add contact, view contact list, edit display_name, link contact to registered user.

---

## Phase 5 — Expense Core

### Agent 5A: Create Expense Edge Function
**Depends on**: Phase 4 complete

**Task**: Implement `create-expense` Edge Function.

**Context to provide**:
- Full atomic write logic from TECH_SPEC.md → Key Algorithms → Expense Edit (the create flow is steps 3c + 3d of that algorithm — write shares and ledger entries without the prior reversal steps)
- Tables: `expenses`, `expense_shares`, `ledger_entries`
- Validation rules: split amounts must sum to `total_amount` within ₹0.01 rounding tolerance
- Payer's own share creates an `expense_shares` row but NOT a `ledger_entry`
- Each non-payer participant creates one `expense_shares` row AND one `ledger_entry` (type: `expense_split`)
- Must update `user_pair_summaries` after insert

**Deliverable**: `supabase/functions/create-expense/index.ts`

---

### Agent 5B: Edit & Delete Expense Edge Functions
**Can run in parallel with**: Agent 5A

**Task**: Implement `edit-expense` and `delete-expense` Edge Functions.

**Context to provide**:
- Edit logic (reversal + correction) from TECH_SPEC.md → Key Algorithms
- Constraint: `paid_by_user_id` cannot change on edit
- Delete: soft-delete `expenses.deleted_at` + write `expense_reversal` entries for all original `expense_split` entries

**Deliverable**: `supabase/functions/edit-expense/index.ts`, `supabase/functions/delete-expense/index.ts`

---

### Agent 5C: Add Expense Flutter UI
**Can run in parallel with**: Agents 5A and 5B

**Task**: Implement the add expense screen and expense detail screen.

**Context to provide**:
- Two-screen flow:
  - Screen 1: amount input, title, who paid (participant selector)
  - Screen 2: split mode selector + inputs, tag selector (optional), notes button + receipt button at bottom (Splitwise-style)
- `expense_detail_screen.dart`: read-only view of expense + shares
- `edit_expense_screen.dart`: same two-screen flow, pre-filled, calls edit endpoint
- `ExpenseRepository`: createExpense, editExpense, deleteExpense, fetchExpense
- Split validation: inline error if amounts don't sum; prompt for remainder
- Design: background `#FFF8F0` (light) / `#1A1A1A` (dark), surface `#FFF8F0` (light) / `#2A2A2A` (dark), primary `#FF850F`, text `#1A1A1A` (light) / `#FFF8F0` (dark), SF Pro typography

**Deliverable**: Full expense creation, edit, and detail UI wired to backend.

---

## Phase 6 — Home Screen & Balances

### Agent 6A: Balance Queries & Home Data
**Depends on**: Phase 5 complete

**Task**: Implement balance computation queries and home screen data endpoint. Can be a Postgres function or a simple Edge Function.

**Context to provide**:
- Balance computation SQL from TECH_SPEC.md
- Home screen needs: all people with non-zero balance, ordered by `oldest_unsettled_date` ASC
- Must handle both registered user pairs (via `user_pair_summaries`) and contact pairs (computed on-demand)

**Deliverable**: Postgres function `get_home_data(user_id)` returning people list + tags list.

---

### Agent 6B: Home Screen + Ledger Tab Flutter
**Can run in parallel with**: Agent 6A

**Task**: Implement home screen, ledger tab, and person detail screen.

**Context to provide**:
- Design: background `#FFF8F0` (light) / `#1A1A1A` (dark), surface `#FFF8F0` (light) / `#2A2A2A` (dark), primary `#FF850F`, text `#1A1A1A` (light) / `#FFF8F0` (dark), SF Pro typography, bold balance numbers
- Home screen:
  - Swipeable summary cards: card 1 net, card 2 you owe, card 3 owed to you
  - People section: max 8 balance tiles, "show all" expands inline
  - Tags section: balance tiles, "show all" expands inline
  - Pull to refresh, offline cached state with "last updated X ago"
- Ledger screen: full transaction history grouped by date, filter bar (by person, by tag)
- Person detail: ledger history with that person, grouped by date, running balance
- Supabase Realtime: subscribe to `ledger_entries` for current user → invalidate home data
- `HomeProvider`, `LedgerRepository`, `LedgerProvider`

**Deliverable**: Working home screen with correct balances and realtime updates.

---

## Phase 7 — Settlement

### Agent 7A: Settlement Edge Function
**Depends on**: Phase 6 complete

**Task**: Implement `record-settlement` Edge Function.

**Context to provide**:
- Accepts: `from_user_id` or `from_contact_id`, `to_user_id` or `to_contact_id`, `amount`, `type` (settlement | write_off), optional `note`
- Validates: calling user must be one of the parties; amount must be positive and ≤ outstanding balance
- Writes single `ledger_entry`, updates `user_pair_summaries`

**Deliverable**: `supabase/functions/record-settlement/index.ts`

---

### Agent 7B: Settlement Flutter UI
**Can run in parallel with**: Agent 7A

**Task**: Implement settlement recording UI across all three entry points.

**Context to provide**:
- Design: background `#FFF8F0` (light) / `#1A1A1A` (dark), surface `#FFF8F0` (light) / `#2A2A2A` (dark), primary `#FF850F`, text `#1A1A1A` (light) / `#FFF8F0` (dark), SF Pro typography
- `record_settlement_screen.dart`: amount input, toggle settlement/write-off, optional note, confirm button
- Entry point 1: from expense detail → pre-fill with share amount
- Entry point 2: from person detail → pre-fill with total balance
- Entry point 3: from tag detail → pre-fill with tag balance
- Write-off displayed distinctly in ledger history ("Written off" vs "Settled")
- `SettlementRepository`

**Deliverable**: All three settlement entry points working. Write-off displays correctly in history.

---

## Phase 8 — Tags & Simplified Settlement

### Agent 8A: Settlement Suggestion + Confirmation Edge Functions
**Depends on**: Phase 6 complete (`confirm-settlement` writes ledger entries directly — does not call `record-settlement`, so no dependency on Phase 7)

**Task**: Implement `suggest-settlement` and `confirm-settlement` Edge Functions.

**Context to provide**:
- Full minimum cash flow algorithm from TECH_SPEC.md → Key Algorithms
- `suggest-settlement`: read-only, returns list of `{from, to, amount}` transactions
- `confirm-settlement`: takes the suggestion list and writes all `settlement` ledger entries in one transaction
- Validate on confirm: calling user must be a participant in at least one suggested transaction

**Deliverable**: Both functions implemented and tested with the A→B→C→A scenario from PRD.

---

### Agent 8B: Tags Flutter UI
**Can run in parallel with**: Agent 8A

**Task**: Implement tag creation and tag detail screen.

**Context to provide**:
- Design: background `#FFF8F0` (light) / `#1A1A1A` (dark), surface `#FFF8F0` (light) / `#2A2A2A` (dark), primary `#FF850F`, text `#1A1A1A` (light) / `#FFF8F0` (dark), SF Pro typography
- Tag creation: inline in add expense screen (type new tag name or select existing)
- `tag_detail_screen.dart`: expense list for this tag, member balances, settlement suggestion card
- `settlement_suggestion_screen.dart`: shows suggested transactions, confirm button
- `TagsRepository`

**Deliverable**: Tags work end to end. Simplified settlement suggestion displays and confirms correctly.

---

## Phase 9 — Invites & Push Notifications

### Agent 9A: Invite & Push Edge Functions
**Depends on**: Phase 3 complete (can run in parallel with phases 4–8)

**Task**: Implement `invite` and `register-push-token` Edge Functions, and push notification trigger.

**Context to provide**:
- `invite`: generate a URL with referrer user ID encoded; return it for the client to share
- `register-push-token`: upsert into `push_tokens`
- Push trigger: after `ledger_entries` insert, send Expo push notification to `to_user_id`'s tokens with message "X added ₹Y for [expense title] — you owe ₹Z"
- Use Expo Push API: `https://exp.host/--/api/v2/push/send`

**Deliverable**: All three implemented. Push notification fires correctly.

---

### Agent 9B: Invite & Push Flutter
**Can run in parallel with**: Agent 9A

**Task**: Implement invite sharing and push notification handling in Flutter.

**Context to provide**:
- Design: background `#FFF8F0` (light) / `#1A1A1A` (dark), surface `#FFF8F0` (light) / `#2A2A2A` (dark), primary `#FF850F`, text `#1A1A1A` (light) / `#FFF8F0` (dark), SF Pro typography
- Share invite: call `invite` function → get URL → `Share.share(url)` via `share_plus`
- Deep link: GoRouter handles `/invite/:token` → if logged in, show home; if not, show auth then home
- Push registration: call `register-push-token` on app start after auth
- Notification tap: navigate to person detail or expense detail based on notification payload

**Deliverable**: Invite share works. Push notifications received and tapped correctly.

---

## Phase 10 — Polish

### Agent 10A: Error States & Loading UI
**Task**: Add loading skeletons, empty states, and error handling across all screens.

**Context**:
- Design: background `#FFF8F0` (light) / `#1A1A1A` (dark), surface `#FFF8F0` (light) / `#2A2A2A` (dark), primary `#FF850F`, text `#1A1A1A` (light) / `#FFF8F0` (dark), SF Pro typography
- Shimmer skeleton: use cream/dark surface tones, not grey
- Every screen needs: loading state, empty state with clear CTA, error state with retry
- Empty home → "Add your first expense" (orange CTA)

---

### Agent 10B: Account Tab
**Task**: Implement the complete account tab.

**Context**:
- Design: background `#FFF8F0` (light) / `#1A1A1A` (dark), surface `#FFF8F0` (light) / `#2A2A2A` (dark), primary `#FF850F`, text `#1A1A1A` (light) / `#FFF8F0` (dark), SF Pro typography
- Note: onboarding and welcome screens are already built by Agent 3B — do not rebuild them
- Account tab (`account_screen.dart`):
  - Profile section: edit name, change avatar
  - Contacts section: link to contacts screen + import from phone (import built last)
  - Notification preferences toggle
  - Dark / light mode toggle (persisted via `shared_preferences`)
  - App version display
  - Logout

---

### Agent 10C: Consistency Check Job
**Task**: Implement a scheduled Supabase Edge Function that recomputes `user_pair_summaries` from scratch nightly and flags any rows where the stored value differs from the computed value.

---

## Parallelisation Summary

```
Phase 1:  1A ║ 1B
Phase 2:  2A ║ 2B  (apply 2A before 2B)
Phase 3:  3A ║ 3B
Phase 4:  4A ║ 4B
Phase 5:  5A ║ 5B ║ 5C
Phase 6:  6A ║ 6B
Phase 7:  7A ║ 7B
Phase 8:  8A ║ 8B
Phase 9:  9A ║ 9B  (can start after Phase 3)
Phase 10: 10A ║ 10B ║ 10C
```

Maximum parallel agents at any point: **3** (Phase 5).
