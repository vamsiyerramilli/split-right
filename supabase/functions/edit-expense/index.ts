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

  if (req.method !== 'PATCH') {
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
  let body: {
    expense_id: string
    title: string
    total_amount: number
    currency: string
    split_type: string
    expense_date: string
    notes?: string | null
    tag_id?: string | null
    paid_by_contact_id?: string | null
    shares: Array<{
      user_id?: string
      contact_id?: string
      share_amount: number
    }>
  }

  try {
    body = await req.json()
  } catch {
    return jsonResponse({ error: 'Invalid JSON body' }, 400)
  }

  const { expense_id, title, total_amount, currency, split_type, expense_date, notes, tag_id, paid_by_contact_id, shares } = body

  // --- Basic validation ---
  if (!expense_id) return jsonResponse({ error: 'expense_id is required' }, 400)
  if (!title || typeof title !== 'string') return jsonResponse({ error: 'title is required' }, 400)
  if (typeof total_amount !== 'number' || total_amount <= 0) return jsonResponse({ error: 'total_amount must be a positive number' }, 400)
  if (!currency || currency.length !== 3) return jsonResponse({ error: 'currency must be a 3-character code' }, 400)
  if (!['percentage', 'amount', 'shares'].includes(split_type)) return jsonResponse({ error: 'split_type must be percentage, amount, or shares' }, 400)
  if (!expense_date) return jsonResponse({ error: 'expense_date is required' }, 400)
  if (!Array.isArray(shares) || shares.length === 0) return jsonResponse({ error: 'shares must be a non-empty array' }, 400)

  // Validate each share has exactly one of user_id / contact_id
  for (const share of shares) {
    const hasUser = !!share.user_id
    const hasContact = !!share.contact_id
    if (hasUser === hasContact) {
      return jsonResponse({ error: 'Each share must have exactly one of user_id or contact_id' }, 400)
    }
    if (typeof share.share_amount !== 'number' || share.share_amount < 0) {
      return jsonResponse({ error: 'Each share must have a non-negative share_amount' }, 400)
    }
  }

  // Validate sum of shares is within ±0.01 of total_amount
  const sharesSum = shares.reduce((acc, s) => acc + s.share_amount, 0)
  if (Math.abs(sharesSum - total_amount) > 0.01) {
    return jsonResponse({ error: `Sum of share_amounts (${sharesSum}) must equal total_amount (${total_amount}) within ±0.01` }, 400)
  }

  // --- Step 1: Fetch original expense, verify ownership ---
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

  // Step 2: payer is immutable — always use original values
  const paidByUserId: string | null = expense.paid_by_user_id ?? null
  const paidByContactId: string | null = expense.paid_by_contact_id ?? null

  // --- Step 3: Fetch original non-deleted expense_shares ---
  const { data: originalShares, error: sharesError } = await supabase
    .from('expense_shares')
    .select('*')
    .eq('expense_id', expense_id)
    .is('deleted_at', null)

  if (sharesError) {
    return jsonResponse({ error: 'Failed to fetch expense shares' }, 500)
  }

  // --- Step 4: Fetch original expense_split ledger entries ---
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

  // --- Step 5a: Write expense_reversal ledger entries ---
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
      // Swap from/to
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

  // --- Step 5b: Soft-delete original expense_shares ---
  const { error: softDeleteSharesError } = await supabase
    .from('expense_shares')
    .update({ deleted_at: new Date().toISOString() })
    .eq('expense_id', expense_id)
    .is('deleted_at', null)

  if (softDeleteSharesError) {
    return jsonResponse({ error: 'Failed to soft-delete original expense shares' }, 500)
  }

  // --- Step 5c: Insert new expense_shares ---
  const newShareRows = shares.map((share) => ({
    expense_id,
    user_id: share.user_id ?? null,
    contact_id: share.contact_id ?? null,
    share_amount: share.share_amount,
  }))

  const { data: insertedShares, error: insertSharesError } = await supabase
    .from('expense_shares')
    .insert(newShareRows)
    .select()

  if (insertSharesError || !insertedShares) {
    return jsonResponse({ error: 'Failed to insert new expense shares' }, 500)
  }

  // --- Step 5d: Insert new expense_split ledger entries for non-payer participants ---
  const newLedgerEntries = insertedShares
    .filter((share: {
      user_id: string | null
      contact_id: string | null
      share_amount: number
    }) => {
      // Skip the payer's own share — no ledger entry for payer
      if (paidByUserId && share.user_id === paidByUserId) return false
      if (paidByContactId && share.contact_id === paidByContactId) return false
      return true
    })
    .map((share: {
      id: string
      user_id: string | null
      contact_id: string | null
      share_amount: number
    }) => ({
      // The participant owes the payer
      from_user_id: share.user_id ?? null,
      from_contact_id: share.contact_id ?? null,
      to_user_id: paidByUserId,
      to_contact_id: paidByContactId,
      amount: share.share_amount,
      currency,
      entry_type: 'expense_split',
      expense_id,
      expense_share_id: share.id,
      created_by_user_id: callerUserId,
    }))

  if (newLedgerEntries.length > 0) {
    const { error: newLedgerError } = await supabase
      .from('ledger_entries')
      .insert(newLedgerEntries)

    if (newLedgerError) {
      return jsonResponse({ error: 'Failed to insert new ledger entries' }, 500)
    }
  }

  // --- Step 5e: UPDATE expenses row ---
  const { data: updatedExpense, error: updateExpenseError } = await supabase
    .from('expenses')
    .update({
      title,
      total_amount,
      currency,
      split_type,
      expense_date,
      notes: notes ?? null,
      tag_id: tag_id ?? null,
      updated_at: new Date().toISOString(),
    })
    .eq('id', expense_id)
    .select()
    .single()

  if (updateExpenseError || !updatedExpense) {
    return jsonResponse({ error: 'Failed to update expense' }, 500)
  }

  return jsonResponse({ expense: updatedExpense, shares: insertedShares })
})
