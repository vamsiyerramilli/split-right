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

  if (req.method !== 'DELETE') {
    return jsonResponse({ error: 'Method not allowed' }, 405)
  }

  // --- Auth ---
  const authHeader = req.headers.get('Authorization')
  if (!authHeader) {
    return jsonResponse({ error: 'Missing Authorization header' }, 401)
  }
  const jwt = authHeader.replace('Bearer ', '')

  const supabase = createClient(
    Deno.env.get('SUPABASE_URL')!,
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
  )

  const { data: { user }, error: authError } = await supabase.auth.getUser(jwt)
  if (authError || !user) {
    return jsonResponse({ error: 'Unauthorized' }, 401)
  }
  const callerUserId = user.id

  // --- Parse body ---
  let body: { expense_id: string }
  try {
    body = await req.json()
  } catch {
    return jsonResponse({ error: 'Invalid JSON body' }, 400)
  }

  const { expense_id } = body
  if (!expense_id) {
    return jsonResponse({ error: 'expense_id is required' }, 400)
  }

  // --- Step 1: Fetch expense, verify ownership ---
  const { data: expense, error: expenseError } = await supabase
    .from('expenses')
    .select('*')
    .eq('id', expense_id)
    .is('deleted_at', null)
    .single()

  if (expenseError || !expense) {
    return jsonResponse({ error: 'Expense not found' }, 404)
  }
  if (expense.created_by_user_id !== callerUserId) {
    return jsonResponse({ error: 'Forbidden: you are not the creator of this expense' }, 403)
  }

  // --- Step 2: Fetch original non-deleted expense_shares ---
  const { data: originalShares, error: sharesError } = await supabase
    .from('expense_shares')
    .select('*')
    .eq('expense_id', expense_id)
    .is('deleted_at', null)

  if (sharesError) {
    return jsonResponse({ error: 'Failed to fetch expense shares' }, 500)
  }

  // --- Step 3: Fetch original expense_split ledger entries ---
  const { data: originalLedgerEntries, error: ledgerError } = await supabase
    .from('ledger_entries')
    .select('*')
    .eq('expense_id', expense_id)
    .eq('entry_type', 'expense_split')

  if (ledgerError) {
    return jsonResponse({ error: 'Failed to fetch ledger entries' }, 500)
  }

  // Fetch existing reversals to avoid re-reversing already-reversed splits
  const { data: existingReversals, error: reversalsError } = await supabase
    .from('ledger_entries')
    .select('expense_share_id')
    .eq('expense_id', expense_id)
    .eq('entry_type', 'expense_reversal')

  if (reversalsError) {
    return jsonResponse({ error: 'Failed to fetch existing reversals' }, 500)
  }

  const alreadyReversedShareIds = new Set(
    (existingReversals ?? [])
      .map((r: { expense_share_id: string | null }) => r.expense_share_id)
      .filter(Boolean) as string[]
  )

  // --- Step 4: Write expense_reversal entries for each unreversed split ---
  const unreversedEntries = (originalLedgerEntries ?? []).filter(
    (e: { expense_share_id: string | null }) =>
      e.expense_share_id == null || !alreadyReversedShareIds.has(e.expense_share_id)
  )

  if (unreversedEntries.length > 0) {
    const reversalEntries = unreversedEntries.map((entry: {
      from_user_id: string | null
      from_contact_id: string | null
      to_user_id: string | null
      to_contact_id: string | null
      amount: number
      currency: string
      expense_id: string
      expense_share_id: string | null
    }) => ({
      // Swap from/to to reverse the debt
      from_user_id: entry.to_user_id,
      from_contact_id: entry.to_contact_id,
      to_user_id: entry.from_user_id,
      to_contact_id: entry.from_contact_id,
      amount: entry.amount,
      currency: entry.currency,
      entry_type: 'expense_reversal',
      expense_id: entry.expense_id,
      expense_share_id: entry.expense_share_id,
      created_by_user_id: callerUserId,
    }))

    const { error: reversalError } = await supabase
      .from('ledger_entries')
      .insert(reversalEntries)

    if (reversalError) {
      return jsonResponse({ error: 'Failed to write reversal entries' }, 500)
    }
  }

  // --- Step 5: Soft-delete the expense ---
  const { error: deleteExpenseError } = await supabase
    .from('expenses')
    .update({ deleted_at: new Date().toISOString() })
    .eq('id', expense_id)

  if (deleteExpenseError) {
    return jsonResponse({ error: 'Failed to soft-delete expense' }, 500)
  }

  // --- Step 6: Soft-delete expense_shares ---
  const { error: deleteSharesError } = await supabase
    .from('expense_shares')
    .update({ deleted_at: new Date().toISOString() })
    .eq('expense_id', expense_id)
    .is('deleted_at', null)

  if (deleteSharesError) {
    return jsonResponse({ error: 'Failed to soft-delete expense shares' }, 500)
  }

  return jsonResponse({ success: true, expense_id })
})
