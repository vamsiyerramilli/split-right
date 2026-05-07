import { serve } from 'https://deno.land/std@0.177.0/http/server.ts'
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

function jsonResponse(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    status,
  })
}

serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  // --- Auth: validate X-Cron-Secret header ---
  const cronSecret = Deno.env.get('CRON_SECRET')
  const incomingSecret = req.headers.get('X-Cron-Secret')
  if (!cronSecret || !incomingSecret || incomingSecret !== cronSecret) {
    return jsonResponse({ error: 'Unauthorized' }, 401)
  }

  const supabase = createClient(
    Deno.env.get('SUPABASE_URL')!,
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
  )

  const issues: Record<string, unknown>[] = []

  // --- Check 1: settled_amount out of range ---
  const { data: outOfRangeRows, error: outOfRangeError } = await supabase
    .from('expense_shares')
    .select('id, expense_id, share_amount, settled_amount')
    .is('deleted_at', null)
    .or('settled_amount.lt.0,settled_amount.gt.share_amount')

  if (outOfRangeError) {
    return jsonResponse({ error: 'Check 1 failed', details: outOfRangeError.message }, 500)
  }

  for (const row of outOfRangeRows ?? []) {
    const issue = {
      type: 'settled_amount_out_of_range',
      share_id: row.id,
      expense_id: row.expense_id,
      share_amount: row.share_amount,
      settled_amount: row.settled_amount,
    }
    issues.push(issue)
    console.warn('consistency-check issue:', JSON.stringify(issue))
  }

  // --- Check 2: shares don't sum to expense total ---
  // Fetch all non-deleted expenses, then aggregate share sums in JS to avoid
  // the need for a raw SQL HAVING clause.
  const { data: expenses, error: expError } = await supabase
    .from('expenses')
    .select('id, title, total_amount')
    .is('deleted_at', null)

  if (expError) {
    return jsonResponse({ error: 'Check 2 failed (expenses fetch)', details: expError.message }, 500)
  }

  if (expenses && expenses.length > 0) {
    const expenseIds = expenses.map((e: { id: string }) => e.id)

    const { data: allShares, error: sharesErr } = await supabase
      .from('expense_shares')
      .select('expense_id, share_amount')
      .in('expense_id', expenseIds)
      .is('deleted_at', null)

    if (sharesErr) {
      return jsonResponse({ error: 'Check 2 failed (shares fetch)', details: sharesErr.message }, 500)
    }

    // Aggregate share sums per expense
    const shareSums: Record<string, number> = {}
    for (const share of allShares ?? []) {
      shareSums[share.expense_id] = (shareSums[share.expense_id] ?? 0) + (share.share_amount as number)
    }

    for (const expense of expenses) {
      const sharesSum = shareSums[expense.id] ?? 0
      if (Math.abs(sharesSum - (expense.total_amount as number)) > 0.01) {
        const issue = {
          type: 'shares_do_not_sum_to_total',
          expense_id: expense.id,
          title: expense.title,
          total_amount: expense.total_amount,
          shares_sum: sharesSum,
        }
        issues.push(issue)
        console.warn('consistency-check issue:', JSON.stringify(issue))
      }
    }
  }

  // --- Check 3: orphaned ledger entries (expense_split with no matching share) ---
  const { data: splitEntries, error: splitError } = await supabase
    .from('ledger_entries')
    .select('id, expense_id, expense_share_id')
    .eq('entry_type', 'expense_split')
    .not('expense_share_id', 'is', null)

  if (splitError) {
    return jsonResponse({ error: 'Check 3 failed', details: splitError.message }, 500)
  }

  if (splitEntries && splitEntries.length > 0) {
    const shareIds = splitEntries
      .map((le: { expense_share_id: string }) => le.expense_share_id)
      .filter(Boolean)

    const { data: existingShares, error: existingErr } = await supabase
      .from('expense_shares')
      .select('id')
      .in('id', shareIds)

    if (existingErr) {
      return jsonResponse({ error: 'Check 3 failed (share lookup)', details: existingErr.message }, 500)
    }

    const existingShareIds = new Set((existingShares ?? []).map((s: { id: string }) => s.id))

    for (const le of splitEntries) {
      if (!existingShareIds.has(le.expense_share_id)) {
        const issue = {
          type: 'orphaned_ledger_entry',
          entry_id: le.id,
          expense_id: le.expense_id,
          expense_share_id: le.expense_share_id,
        }
        issues.push(issue)
        console.warn('consistency-check issue:', JSON.stringify(issue))
      }
    }
  }

  // --- Check 4: unmatched reversals (expense_reversal with no matching expense_split) ---
  const { data: reversalEntries, error: reversalError } = await supabase
    .from('ledger_entries')
    .select('id, expense_share_id')
    .eq('entry_type', 'expense_reversal')
    .not('expense_share_id', 'is', null)

  if (reversalError) {
    return jsonResponse({ error: 'Check 4 failed', details: reversalError.message }, 500)
  }

  if (reversalEntries && reversalEntries.length > 0) {
    const reversalShareIds = reversalEntries
      .map((le: { expense_share_id: string }) => le.expense_share_id)
      .filter(Boolean)

    // Find which of those share IDs have a matching expense_split entry
    const { data: matchingSplits, error: matchErr } = await supabase
      .from('ledger_entries')
      .select('expense_share_id')
      .eq('entry_type', 'expense_split')
      .in('expense_share_id', reversalShareIds)

    if (matchErr) {
      return jsonResponse({ error: 'Check 4 failed (split lookup)', details: matchErr.message }, 500)
    }

    const matchedShareIds = new Set(
      (matchingSplits ?? []).map((le: { expense_share_id: string }) => le.expense_share_id),
    )

    for (const le of reversalEntries) {
      if (!matchedShareIds.has(le.expense_share_id)) {
        const issue = {
          type: 'unmatched_reversal',
          entry_id: le.id,
          expense_share_id: le.expense_share_id,
        }
        issues.push(issue)
        console.warn('consistency-check issue:', JSON.stringify(issue))
      }
    }
  }

  // --- Build summary ---
  const summary = {
    settled_amount_out_of_range: issues.filter((i) => i.type === 'settled_amount_out_of_range').length,
    shares_do_not_sum_to_total: issues.filter((i) => i.type === 'shares_do_not_sum_to_total').length,
    orphaned_ledger_entries: issues.filter((i) => i.type === 'orphaned_ledger_entry').length,
    unmatched_reversals: issues.filter((i) => i.type === 'unmatched_reversal').length,
  }

  if (issues.length === 0) {
    console.log('consistency-check: all clear')
  }

  return jsonResponse({
    checked_at: new Date().toISOString(),
    issues_found: issues.length,
    issues,
    summary,
  })
})
