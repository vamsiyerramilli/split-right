# SplitRight — V2 Product Requirements Document

This document captures design decisions, architectural changes, and features deferred from V1. It is a living document — items move here when they are explicitly decided against for V1, when a better design emerges mid-build, or when a V1 decision is known to be a stepping stone toward something better.

See [TECH_SPEC.md](TECH_SPEC.md) for the V1 technical architecture that V2 would build on or replace.

---

## Architecture: Versioned Shares Model

### What V1 does

V1 uses an **append-only ledger** (`ledger_entries` table). Every expense creates `expense_split` entries. Every edit or delete creates `expense_reversal` entries that cancel the originals. Balance = sum of all entries (splits and reversals net to zero; settlements reduce the balance).

This mirrors double-entry bookkeeping: nothing is ever mutated, every change is a new row.

### The V2 proposal

Replace `expense_split` and `expense_reversal` entry types with a **versioned shares model**:

- Balance is computed directly from `expense_shares` where `deleted_at IS NULL` (current version)
- Editing an expense soft-deletes old shares and inserts new ones — no reversal entries written
- Deleting an expense soft-deletes all current shares — no reversal entries written
- `ledger_entries` is retained only for `settlement` and `write_off` entries (which have no share equivalent)
- Balance = sum of current `expense_shares` (joined to `expenses` for payer) + settlement/write_off entries

### Full comparison

| Dimension | V1 (Ledger) | V2 (Versioning) |
|---|---|---|
| Edit creates | reversal + new split entries | soft-delete old shares + new share rows |
| Delete creates | reversal entries | soft-delete all shares |
| Balance query | sum all `ledger_entries`, dedup by share_id | sum current `expense_shares` + settlement entries |
| Ledger history screen | single query on `ledger_entries` | UNION of current shares (+ expense join) and settlement entries, ordered by timestamp |
| Audit trail | complete — every accounting event timestamped; balance reconstructable at any point in time | partial — old share rows preserved via soft-delete, but no explicit "edit event" with a balance delta |
| Double-submit safety | needs edge function fix (skip already-reversed shares) | soft-delete is idempotent; INSERT of new shares still needs idempotency key |
| Client-side complexity | share_id deduplication required in `computeBalances` | no dedup logic needed; just filter `deleted_at IS NULL` |
| Schema change from V1 | none | remove `expense_split`/`expense_reversal` from `ledger_entries`; data migration for existing entries |
| Migration cost | low | high — schema migration + data migration + rewrite of 3 edge functions + rewrite of balance computation + rewrite of ledger history query |
| Query simplicity | one table, uniform treatment | two sources (shares + settlements) must be merged |

### Why V1 chose the ledger model

- Complete audit trail — every balance change is a permanent, timestamped event
- Single source of truth for all financial data (one table, one query)
- Uniform treatment — settlements, splits, and reversals all share the same schema
- Zero schema migration risk at launch

### Why V2 should consider versioning

- No reversal logic means no class of duplicate-reversal bugs
- `computeBalances` becomes a simple filtered sum — no share_id deduplication
- Conceptually cleaner: "what do people owe" = current shares, full stop
- Easier to reason about correctness when editing or deleting

### V1 mitigations (already in place)

While on the ledger model, two safeguards prevent the duplicate-reversal bug from corrupting data:

1. **Edge function fix** (to be applied): before writing reversals, fetch existing reversal entries for the expense and exclude splits whose `expense_share_id` already has a reversal. This prevents a second edit from re-reversing already-dead splits.

2. **Client-side deduplication** (already in `LedgerRepository.computeBalances`): build `reversedShareIds` from all reversal entries; skip reversal entries entirely; skip splits whose share_id is in the set. One duplicate reversal or ten — the balance is always correct.

### Migration path V1 → V2

1. Stop writing `expense_split` and `expense_reversal` to `ledger_entries` (edge function changes)
2. Rewrite balance computation to query `expense_shares` (current) joined with `expenses`
3. Rewrite ledger history screen to UNION shares + settlement entries
4. Keep existing `expense_split`/`expense_reversal` rows for historical records — they can be queried for the immutable history UI (see below)
5. Add idempotency key (request UUID) to edit/delete endpoints to prevent double-submit

---

## Settlement Attribution: FIFO

### What V1 does

V1 uses **pro-rated settlement attribution** for tag balances. When a person partially settles their debt:

```
tag_contribution = gross_tag_amount × (net_balance / gross_total)
```

Settlements are distributed proportionally across all of a person's tags. See `LedgerRepository.computeTagBalances` and [TECH_SPEC.md — Tag Balance Computation](TECH_SPEC.md).

### The V2 proposal

Replace pro-rating with **FIFO settlement attribution**:

- Settlements are applied against the oldest expense first, consuming it fully before moving to the next
- Each expense share has a clear state: fully paid, partially paid, or unpaid
- Tag attribution is exact — a settlement against a "Goa Trip" expense reduces the Goa Trip balance by exactly the settled amount, with no approximation

### Why FIFO is better

- Deterministic: no approximation, no floating-point drift across tags
- Per-expense settlement state is auditable — "this ₹500 expense is 60% paid"
- Enables "show paid-off expenses as archived" in the ledger history
- Works naturally with the versioned shares model (each share has a remaining_amount)

### Why V1 uses pro-rating

- FIFO requires tracking settlement state per expense share (additional column or table)
- Requires ordering settlements and expenses by date for computation
- Adds complexity to the balance query
- Pro-rating is a good approximation for the common case (one tag per person)

### Implementation note

FIFO attribution pairs naturally with the versioned shares model: add a `settled_amount` column to `expense_shares` and update it as settlements are applied (oldest first). This changes settlement recording from a simple ledger entry insert to a multi-step update across shares — significant complexity, appropriate for V2.

---

## Immutable Ledger History UI

### What V1 does

V1 filters reversed entries from the ledger and person detail screens — deleted and edited expenses simply disappear from the visible list. The underlying data is immutable but the UI hides the history.

### The V2 proposal

Show the full history, similar to a bank statement:

- Edited expenses: show old row (struck through) + corrected row, with an "edited" chip between them
- Deleted expenses: show original row (struck through) at ₹0 with a "deleted" label
- Group original + reversal + correction visually under the same expense ID
- Soft-deleted expense rows must still return their title via the `expenses(title)` join so struck-through rows are labelled correctly

### Dependency

This feature is easier to build on the **ledger model** (V1) than on the versioning model, because reversal entries carry the full original data. On the versioning model, you'd reconstruct history from soft-deleted share rows joined to expenses — achievable, but requires querying `deleted_at IS NOT NULL` rows as well.

---

## Other Deferred Features

These were explicitly cut from V1 and belong in V2 planning:

| Feature | Reason deferred | Notes |
|---|---|---|
| Recurring expenses | Scheduling infra + edge cases around membership changes | Needs a jobs/scheduling layer |
| UPI / payment facilitation | Regulatory overhead (PA licence) | Explore razorpay/cashfree PA route |
| Multi-currency | Adds complexity to every balance query | Need exchange rate source + display logic |
| Web app | Mobile-only for V1 | Share links point to app store |
| Expense comments / activity feed | Adds read model complexity without unblocking core JTBD | Nice social layer for V2 |
| Inline contact creation in pickers | UX polish; contacts must be pre-added in V1 | Single sheet flow, inline search + create |
| Debt simplification across tags | Tag-scoped only in V1 | Global minimum cash flow algorithm |
| Recurring split templates | Not in V1 scope | "Use this split again" shortcut |
| FIFO settlement attribution | See above | Pairs with versioned shares |
| Immutable ledger history UI | See above | Phase 10 in V1 plan, full version in V2 |
| Receipt photo upload | No storage infrastructure in V1; button removed from add/edit expense screens | Needs Supabase Storage bucket + image picker + CDN URL on expense row |
