# SplitRight — Product Requirements Document

## Background

Splitwise pioneered shared expense tracking and proved the concept has real, everyday utility. But it has grown increasingly hostile to its own users — forcing them into paid plans, restricting core features arbitrarily, and adding complexity that obscures the simple thing people actually want: to know who owes whom, and how much.

SplitRight is a focused reimagining of that core loop. No bloat, no paywalls, no friction. Just a clean, fast way to track shared expenses and settle up.

---

## Target Users

**Primary**: Urban Indians, 22–35, who regularly split expenses — dinners, trips, rent, groceries — with friends, roommates, or colleagues.

**Secondary**: Anyone pulled into the app because a primary user added them to a shared expense.

---

## Jobs to Be Done

1. When I pay for a group expense, I want to track what each person owes me without mental math or awkward reminders, so I can get paid back without friction.

2. When I owe someone money, I want to see a clear running total across all our expenses, so I know exactly what to pay back without asking.

3. When our group trip ends, I want to know the minimum number of payments needed to settle everything between everyone, so we can close it out cleanly without a spreadsheet.

4. When I pay someone back partially, I want the balance to update automatically, so neither of us has to track the remaining amount manually.

5. When someone I added eventually joins the app, I want my existing expense history with them to carry over automatically, so my records stay intact.

6. When a debt is too small or old to bother collecting, I want to write it off cleanly, so my balance stays accurate without an awkward conversation.

7. When a group expense was split unevenly, I want to specify exact amounts or percentages per person, so the split reflects what actually happened.

---

## MVP Features

### Authentication
- Login with mobile number + SMS OTP
- Phone number is the canonical identifier for every user
- First-time onboarding flow: phone → OTP → name entry → welcome screen (full orange, logo, "Welcome [name]", auto-transitions after 1.5s) → home
- Returning users go directly to home after OTP

### Expense Tracking
- Add an expense with a title, amount, date, and optional note
- Attach a receipt photo (optional)
- Specify who paid
- Split the expense in four modes:
  - **Percentage** — each person assigned a percentage; defaults to equal distribution (e.g. 3 people → 33.33% each). Equal split is not a separate mode — it is percentage with pre-filled equal values. Calculated rupee amount shown below each input.
  - **Amount** — each person assigned an exact rupee amount
  - **Shares** — ratio-based split (e.g. 2 and 1 → first person pays ₹2/3, second pays ₹1/3); calculated rupee amount shown per person
- Payer is included in the split by default; must explicitly exclude themselves
- If amounts/percentages/shares don't sum to total, app shows "₹X unassigned" warning and offers "Assign to me" shortcut
- Expenses can be tagged with one tag (optional)
- Expenses can exist outside any tag — directly between two or more people

### Contacts
- Add anyone to split with — registered on SplitRight or not
- Name-only contacts: tracked as a personal ledger until linked to a real account
- Contacts with a phone number: automatically linked when that person signs up
- Display logic: show registered user's chosen name if linked, else the name you gave them when adding

### Tags (Groups)
- Create ephemeral tags to organise expenses (e.g. "Goa Trip", "March Rent")
- Tags are labels on expenses — not separate accounting buckets
- One tag per expense
- Tags naturally fade once their balances are settled — no permanent "dead groups"

**Tag detail screen** shows:
- All expenses tagged with this tag
- Each member's outstanding balance *within this tag context* (pro-rated from their global person balance — see Settlement section)
- Two settlement flows available from this screen:
  1. **Individual settle-up**: tap any member to go to the record-settlement screen pre-filled with their tag-context balance. Settles person-to-person (no tag on the ledger entry); their tag balance updates via pro-rating automatically.
  2. **Simplified settlement**: app suggests the minimum number of transactions to zero out all balances within the tag. "Confirm & settle" writes all suggested entries at once.

### Settlement
- Running ledger model: every transaction (expense split or repayment) is a ledger entry that moves the balance
- Balance between two people is always global — spans all tags and direct expenses
- Three entry points to log a settlement:
  - From an expense view (pre-fills that expense's share amount)
  - From a person's balance view (pre-fills their total outstanding balance)
  - From a tag detail view — tap an individual member (pre-fills their pro-rated tag contribution for that tag)
- **Write-off**: creditor can forgive a debt (partial or full) without money changing hands — logged as a distinct entry type, displayed separately in history
- All settlements are manual in V1 — marked by the user after payment happens outside the app

**Tag balance and settlements**: A tag's outstanding balance is derived from the person's settlement ratio, not from tagging the settlement itself. When a person's debt is partially or fully settled:
  - Their gross expense amount per tag is computed (sum of unreverted expense splits with that tag)
  - Their settlement ratio is: `net_balance / gross_total`
  - Each tag balance = `gross_tag_amount × settlement_ratio`
  - **Single tag case**: settlement maps 1:1 — if all of a person's expenses share one tag, their tag balance equals their person balance exactly
  - **Multiple tags case** (one expense = one tag, but a person can owe across several differently-tagged expenses): settlement is distributed proportionally across tags based on each tag's share of that person's gross total. This is an automatic pro-ration — no UX needed from the user

### Simplified Settlement (per tag)
- Within a tag, the app computes the minimum number of transactions to zero out all balances
- Example: A owes B ₹200, B owes C ₹100, C owes A ₹50 → suggested: A pays B ₹100, A pays C ₹50 (2 transactions instead of 3)
- Suggestion is tag-scoped (computed from that tag's expenses only)
- Actual settlement entries reduce the global bilateral balance

### Navigation
Three tabs + persistent FAB:
- **Home** — balances overview
- **Ledger** — full transaction history
- **Account** — profile and settings
- **FAB (+)** — always opens add expense screen, visible across all tabs

### Home Tab
Summary card (swipeable, 3 cards):
1. Net position (primary — bold single number)
2. Total you owe
3. Total owed to you

People section (~60% of screen height):
- Flat list of everyone with an outstanding balance, max 8 shown by default
- Each row: name, net amount owed/owing, days since due
- "Show all" expands inline, pushing content down
- Tap a person → person detail screen

Tags section (~20% of screen height):
- List of tags with outstanding balances
- "Show all" expands inline
- Tap a tag → tag detail screen with expenses + member balances + simplified settlement suggestion

### Ledger Tab
- Full transaction history for the logged-in user
- Grouped by date
- Filterable by person and by tag

### Account Tab
- Profile (name, avatar)
- Contacts (manual add + import from phone — built last in V1)
- Notification preferences
- Dark / light mode toggle
- App version

### Invites
- Invite via native OS share sheet — user picks WhatsApp, SMS, or any app
- No WhatsApp Business API dependency

---

## What Is NOT in V1

| Feature | Reason |
|---|---|
| Recurring expenses | Scheduling infra + edge cases around membership changes |
| UPI / payment facilitation | Regulatory overhead (PA licence) |
| Multi-currency | Adds complexity to every balance query |
| Web app | Mobile-only; invite links point to app download |
| Expense editing of `paid_by` | Treated as delete + recreate |
| Debt simplification across tags | Tag-scoped only in V1 |
| Expense comments / activity feed | Nice-to-have; deferred to v2 — adds read model complexity without unblocking any core job-to-be-done |
| Inline contact creation inside pickers | Deferred — contacts must be added via the Contacts screen before appearing in the Split With / Paid By pickers during expense creation |
| Immutable ledger history in UI | All transactions are permanent in the UI — edits show old + new amounts, deletes show a ₹0 reversal row. Deferred to Phase 10 polish. |
| Tag-level settlement attribution via settlement entry | Settlements carry no tag; tag balances are derived via pro-rating against the person's settlement ratio. No "which tag?" UX prompt needed. V2 candidate: FIFO settlement attribution (oldest expense settled first), which would give deterministic per-tag attribution without pro-rating approximation. |

---

## Key Product Decisions

| # | Decision |
|---|---|
| 1 | V1 tracks splits only — no payment facilitation |
| 2 | Name-only contacts are personal ledger entries until linked |
| 3 | Settlement is manual, marked by the user |
| 4 | Expenses can exist outside tags |
| 5 | Running ledger model — balance is always computed, never stored as primary data |
| 6 | Tags are ephemeral labels, not accounting buckets |
| 7 | Simplified settlement is computed per-tag, applied to global balance |
| 8 | Recurring payments deferred to v2 |
| 9 | Unregistered users never enter `users` table — live in `user_contacts` until they join |
| 10 | Balance is always global between two people |
| 11 | Invites via native share sheet; login via SMS OTP |
| 12 | Split remainder: prompt to assign to self, else hold as unaccounted |
| 13 | Payer included in split by default |
| 14 | Write-off is a first-class entry type |
| 15 | Expense editing uses reversal + correction entries — ledger is append-only |
| 16 | One tag per expense |
| 17 | Contact display name: show registered user's own name if linked; show owner-entered name otherwise |
| 18 | "Equal" is not a separate split mode — it is Percentage with equal values pre-filled. The three split modes are: Percentage, Amount, Shares |
| 19 | Any participant can be the payer — not just the current user. If the payer is an unregistered contact, `paid_by_contact_id` is stored; if registered, `paid_by_user_id`. Exactly one must be set. |
| 20 | "Split with" appears above "Paid by" on the add expense screen — split with is used every time; paid by defaults to Me and is only changed occasionally. |
| 21 | Payer is NOT automatically added to the split. The user controls who is in the split; the payer may or may not be a participant (e.g. "Rahul paid for the group but he doesn't share in the cost"). |
| 22 | Solo-expense warning shown when advancing to the split screen (not at save time) — so the user can still go back and add people. |
| 23 | Person detail entries include both contact-ID and user-ID path ledger entries. When a contact registers (linked_user_id set), older entries used the contact-ID columns; newer entries use user-ID columns. Both must be fetched to show a complete, accurate history and avoid balance mismatches between the home screen and the person detail screen. |
| 24 | Tag balance is settlement-aware via pro-rating: each tag's outstanding balance = gross_tag_amount × (net_person_balance / gross_person_total). If a person is fully settled, all their tags show zero. Partial settlements distribute proportionally across all their tags. |
