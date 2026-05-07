# SplitRight — FIFO Settlement Spec

This document specifies the design and implementation plan for replacing the current pro-rated settlement model with FIFO (First-In, First-Out) settlement attribution.

See [V2_PRD.md](V2_PRD.md) for why this was originally earmarked for V2 and [TECH_SPEC.md](TECH_SPEC.md) for the V1 architecture this builds on.

---

## What Changes and Why

### Current model (pro-rated)

When a settlement of ₹500 is recorded against a person with ₹1,000 total debt, it is distributed proportionally across all tags:

```
tag_contribution = gross_tag_amount × (net_balance / gross_total)
```

This is an approximation. It works well when a person has one tag, but becomes increasingly inaccurate as expenses span multiple tags. Crucially, there is no per-expense settlement state — you cannot say "this specific ₹500 expense is fully paid."

### FIFO model

Settlements are applied against the oldest expense first. A settlement of ₹500 against a ₹300 expense and a ₹400 expense (oldest first) would:
1. Fully clear the ₹300 expense (₹200 remaining from the settlement)
2. Partially clear the ₹400 expense (₹200 applied, ₹200 still outstanding)

Balance = `SUM(share_amount − settled_amount)` for all active (non-deleted) shares.

This is exact, not approximate.

---

## Schema Change

Add one column to `expense_shares`:

```sql
ALTER TABLE expense_shares
  ADD COLUMN settled_amount numeric(12,2) NOT NULL DEFAULT 0
  CHECK (settled_amount >= 0 AND settled_amount <= share_amount);
```

No other schema changes. The ledger remains as-is for audit history. The balance computation source shifts from `ledger_entries` to `expense_shares`.

**Data cleanup**: All existing test records will be wiped before this migration runs. No backfill migration needed.

---

## Settlement Contexts

There are four settlement contexts. Each defines a different scope for FIFO — which expense shares are eligible to receive the settlement payment.

### Context 1: Expense

**Entry point**: Expense detail screen → "Settle this expense"
**FIFO scope**: Only the single expense share for this debtor on this expense
**Parameters**: `expense_id`

Since there is only one share in scope, FIFO is trivially: apply the settlement amount to that share (up to its outstanding balance).

### Context 2: Person

**Entry point**: Person detail screen → "Settle up"
**FIFO scope**: All active shares where debtor = counterparty, ordered by `expense_date` ascending
**Parameters**: *(neither `tag_id` nor `expense_id`)*

The counterparty is already identified by the `from`/`to` fields in the request — no separate `person_id` parameter is needed or useful. See [Parameter Design](#parameter-design) below.

### Context 3: Tag × Member

**Entry point**: Tag detail screen → tap a member → settle screen
**FIFO scope**: Active shares in this tag where debtor = that member, ordered by `expense_date` ascending
**Parameters**: `tag_id`

Again, the member is already identified by `from`/`to`. `tag_id` narrows the share fetch to expenses that belong to the tag.

### Context 4: Tag × All (Simplified Settlement)

**Entry point**: Tag detail screen → "Simplified Settlement" → Confirm
**FIFO scope**: Per transfer in the suggestion — each transfer is a (from, to, amount) pair, scoped to the tag
**Parameters**: `tag_id` on `confirm-settlement`

This is a batch operation. Each transfer in the batch applies FIFO within the tag for that specific debtor → creditor pair.

---

## Parameter Design

### Why `from`/`to` is sufficient — no separate `person_id` needed

In `record-settlement`, the request always describes a single payment from one party to another:

```
from_user_id / from_contact_id  → the party paying
to_user_id / to_contact_id      → the party being paid
```

This pair fully identifies the debtor and creditor. To scope FIFO, the function needs to know:
1. Which debtor's shares to look at → `from` party
2. Which creditor's shares to look at → `to` party
3. Optionally, restrict to a tag → `tag_id`
4. Optionally, restrict to a single expense → `expense_id`

A separate `person_id` would be redundant because the person IS the `from` party. The only time a `person_id` would add information is if you wanted to settle *on behalf of* someone else — which is not a supported flow.

### Why not pass both `tag_id` and `expense_id`?

They are mutually exclusive scopes. An expense already belongs to at most one tag; passing both would either be redundant (expense is in the tag) or contradictory (expense is not in the tag). The edge function uses whichever is provided, with `expense_id` taking precedence if both are somehow passed.

### Final interface

**`record-settlement`** (handles contexts 1, 2, 3):
```
POST /record-settlement
{
  from_user_id?:    string   // payer (user)
  from_contact_id?: string   // payer (contact)
  to_user_id?:      string   // payee (user)
  to_contact_id?:   string   // payee (contact)
  amount:           number
  type:             'settlement' | 'write_off'
  note?:            string
  tag_id?:          string   // context 3: scope FIFO to this tag
  expense_id?:      string   // context 1: scope FIFO to this expense
}
```

**`confirm-settlement`** (handles context 4):
```
POST /confirm-settlement
{
  transfers: Array<{
    from_user_id?:    string
    from_contact_id?: string
    to_user_id?:      string
    to_contact_id?:   string
    amount:           number
  }>
  tag_id: string   // required — simplified settlement is always tag-scoped
}
```

---

## FIFO Distribution Algorithm

Used by both `record-settlement` and `confirm-settlement`.

```
function applyFIFO(debtorKey, creditorKey, amount, tagId?, expenseId?):
  shares = fetchShares(debtorKey, creditorKey, tagId, expenseId)
    // WHERE debtor matches from-party, creditor matches to-party
    // AND deleted_at IS NULL
    // AND settled_amount < share_amount   ← only unsettled/partial shares
    // ORDER BY expense_date ASC, created_at ASC

  remaining = amount

  for share in shares:
    if remaining <= 0: break
    available = share.share_amount - share.settled_amount
    apply = min(remaining, available)
    UPDATE expense_shares SET settled_amount = settled_amount + apply WHERE id = share.id
    remaining -= apply

  return remaining   // > 0 means overpayment beyond all outstanding shares
```

Overpayment: if `remaining > 0` after all shares are exhausted, write the ledger entry for the full amount anyway. The outstanding balance simply goes negative (they've overpaid). This is rare but should not be an error.

---

## Balance Computation

### Current (ledger-based, with dedup)

```
balance = SUM of expense_split entries
        − SUM of settlement entries
        (with reversal dedup)
```

### New (share-based, exact)

```
balance = SUM(share_amount − settled_amount)
          for active shares (deleted_at IS NULL)
          where debtor = counterparty
```

No reversal dedup needed. No pro-rating needed.

The `reversedShareIds` set and all reversal-skipping logic in `computeBalances`, `computeTagBalances`, and `computeTagMemberBalances` is removed.

### Tag balance

```
tag_balance = SUM(share_amount − settled_amount)
              for active shares in expenses WHERE tag_id = X
              where debtor = counterparty
```

Exact, no approximation.

### What still uses the ledger

- Ledger history tab (transaction feed) — still reads `ledger_entries`
- Person detail transaction list — still reads `ledger_entries`
- Settlement/write-off entries — still written to `ledger_entries` as audit record

The ledger becomes a pure audit log. Balance computation moves entirely to `expense_shares`.

---

## Flutter Changes

### Repositories

**`LedgerRepository`**

| Method | Change |
|---|---|
| `fetchMyLedgerEntries` | No change (still used for history) |
| `fetchEntriesForContact` | No change (still used for person detail history) |
| `computeBalances` | **Replace** with share-based query: `SUM(share_amount − settled_amount)` per counterparty |
| `computeTagBalances` | **Replace** with share-based query filtered by tag |
| `computeTagMemberBalances` | **Replace** with share-based query filtered by tag + counterparty |

The three `compute*` methods currently do in-memory calculation over ledger entries. They will instead query `expense_shares` directly and do a simple sum.

**`SettlementRepository`**

| Method | Change |
|---|---|
| `recordSettlement` | Add optional `tagId` and `expenseId` parameters, pass through to edge function |

**`TagsRepository`**

| Method | Change |
|---|---|
| `confirmSettlement` | Add `tagId` parameter (required), pass through |

### Screens

**`RecordSettlementScreen`**
- Add optional `tagId` and `expenseId` constructor parameters
- Pass through to `SettlementRepository.recordSettlement`

**`TagDetailScreen`**
- Member tile tap: pass `tagId` to `RecordSettlementScreen`
- No other UI changes

**`PersonDetailScreen`**
- No changes (uses person scope, no tag/expense parameters)

### Providers

`homeDataProvider` and balance-related providers: the compute methods change underneath but the provider structure and return types are unchanged. No provider refactoring needed.

---

## Edge Function Changes

### `record-settlement`

Current: validates parties, writes one `ledger_entries` row.

New:
1. Parse and validate (same as current, plus optional `tag_id`/`expense_id`)
2. Run FIFO distribution: fetch eligible shares, update `settled_amount` per share
3. Write one `ledger_entries` row as audit record (same as today)
4. Return success

### `confirm-settlement`

Current: validates parties, bulk-inserts `ledger_entries` rows.

New:
1. Parse transfers array, validate `tag_id` is present
2. For each transfer: run FIFO distribution (same algorithm, scoped to tag)
3. Bulk-insert one `ledger_entries` row per transfer as audit record
4. Return success

### Other edge functions

No changes to `create-expense`, `edit-expense`, `delete-expense`. New shares start at `settled_amount = 0`. Soft-deleted shares (from edits/deletes) keep whatever `settled_amount` they had — they are excluded from balance queries by `deleted_at IS NULL`.

---

## What Is Removed

- `reversedShareIds` set in all three `compute*` methods
- Pro-rating formula (`tag_contribution = gross_tag_amount × (net_balance / gross_total)`)
- The in-memory ledger entry aggregation in `computeBalances` / `computeTagBalances`

The client-side dedup safeguard (added to handle duplicate reversal entries from the double-submit bug) becomes unnecessary for balance computation. It can remain in the ledger history display logic if we ever implement the immutable history UI (Phase 10).

---

## What Is Not Changed

- Ledger model (append-only, `expense_split`/`expense_reversal` entries still written on create/edit/delete)
- All UI screens except `RecordSettlementScreen` (minor parameter addition)
- All providers (structure unchanged)
- Router
- Auth, contacts, expense creation/editing flows
- `suggest-settlement` edge function (already computes from shares after this change; may simplify further)

---

## Risks and Edge Cases

| Case | Handling |
|---|---|
| Overpayment (settlement > total outstanding) | FIFO exhausts all shares; remaining amount is written to ledger but balance goes negative. Not blocked. |
| Edit after partial settlement | Old shares (with `settled_amount > 0`) are soft-deleted; new shares start at 0. The settled amount is effectively lost from the new share's perspective. This is a known V1 limitation — V2 will handle via versioned shares. |
| Write-off | Same FIFO distribution as settlement. Marks shares as paid without actual money movement. |
| Expense with `settled_amount = share_amount` | Fully paid. Excluded from FIFO share fetch (`settled_amount < share_amount`). |

---

## Implementation Order

1. DB migration: add `settled_amount` to `expense_shares`
2. Wipe test data
3. `record-settlement` edge function rewrite
4. `confirm-settlement` edge function rewrite
5. `LedgerRepository.computeBalances` rewrite (share-based)
6. `LedgerRepository.computeTagBalances` rewrite
7. `LedgerRepository.computeTagMemberBalances` rewrite
8. `SettlementRepository` + `TagsRepository` parameter additions
9. `RecordSettlementScreen` parameter addition
10. `TagDetailScreen` pass `tagId` to settle screen
11. Deploy and test all four contexts
