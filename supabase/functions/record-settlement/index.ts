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

// Applies FIFO against eligible shares, returns share_id → new settled_amount map.
async function applyFifo(
  supabase: ReturnType<typeof createClient>,
  opts: {
    creditorUserId: string | null
    creditorContactId: string | null
    debtorUserId: string | null
    debtorContactId: string | null
    amount: number
    tagId?: string | null
    expenseId?: string | null
  },
): Promise<void> {
  const { creditorUserId, creditorContactId, debtorUserId, debtorContactId, amount, tagId, expenseId } = opts

  // Step 1: resolve expense IDs in scope
  let expenseIds: string[] = []

  if (expenseId) {
    expenseIds = [expenseId]
  } else {
    // Expenses where the creditor is the payer
    let expQuery = supabase
      .from('expenses')
      .select('id')
      .is('deleted_at', null)

    if (creditorUserId) {
      expQuery = expQuery.eq('paid_by_user_id', creditorUserId)
    } else if (creditorContactId) {
      expQuery = expQuery.eq('paid_by_contact_id', creditorContactId)
    } else {
      return // no creditor identified, nothing to do
    }

    if (tagId) expQuery = expQuery.eq('tag_id', tagId)

    const { data: expRows, error: expError } = await expQuery
    if (expError || !expRows) return
    expenseIds = expRows.map((e: { id: string }) => e.id)
  }

  if (expenseIds.length === 0) return

  // Step 2: fetch eligible shares for the debtor in those expenses
  let shareQuery = supabase
    .from('expense_shares')
    .select('id, share_amount, settled_amount, expenses!inner(expense_date)')
    .in('expense_id', expenseIds)
    .is('deleted_at', null)

  if (debtorUserId) {
    shareQuery = shareQuery.eq('user_id', debtorUserId)
  } else if (debtorContactId) {
    shareQuery = shareQuery.eq('contact_id', debtorContactId)
  } else {
    return
  }

  const { data: shares, error: sharesError } = await shareQuery
  if (sharesError || !shares || shares.length === 0) return

  // Step 3: sort by expense_date ASC (FIFO — oldest first)
  shares.sort((a: any, b: any) =>
    new Date(a.expenses.expense_date).getTime() - new Date(b.expenses.expense_date).getTime()
  )

  // Step 4: walk shares and compute updates
  const updates: { id: string; settled_amount: number }[] = []
  let remaining = amount

  for (const share of shares) {
    if (remaining < 0.01) break
    const available = (share.share_amount as number) - (share.settled_amount as number)
    if (available < 0.01) continue
    const apply = Math.min(remaining, available)
    updates.push({ id: share.id as string, settled_amount: (share.settled_amount as number) + apply })
    remaining -= apply
  }

  // Step 5: apply updates (in parallel — not individually atomic, acceptable for V1)
  if (updates.length > 0) {
    await Promise.all(
      updates.map((u) =>
        supabase
          .from('expense_shares')
          .update({ settled_amount: u.settled_amount })
          .eq('id', u.id)
      ),
    )
  }
}

serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  if (req.method !== 'POST') {
    return jsonResponse({ error: 'Method not allowed' }, 405)
  }

  // --- Auth ---
  const authHeader = req.headers.get('Authorization')
  if (!authHeader) {
    return jsonResponse({ error: 'Missing Authorization header' }, 401)
  }

  const supabase = createClient(
    Deno.env.get('SUPABASE_URL')!,
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
  )

  const { data: { user }, error: authError } = await supabase.auth.getUser(
    authHeader.replace('Bearer ', ''),
  )
  if (authError || !user) {
    return jsonResponse({ error: 'Unauthorized' }, 401)
  }
  const callerUserId = user.id

  // --- Parse body ---
  let body: {
    from_user_id?: string
    from_contact_id?: string
    to_user_id?: string
    to_contact_id?: string
    amount: number
    type: string
    note?: string
    tag_id?: string
    expense_id?: string
  }
  try {
    body = await req.json()
  } catch {
    return jsonResponse({ error: 'Invalid JSON body' }, 400)
  }

  const { from_user_id, from_contact_id, to_user_id, to_contact_id, amount, type, note, tag_id, expense_id } = body

  // --- Validate ---
  if (!amount || amount <= 0) {
    return jsonResponse({ error: 'amount must be positive' }, 400)
  }
  if (type !== 'settlement' && type !== 'write_off') {
    return jsonResponse({ error: 'type must be settlement or write_off' }, 400)
  }
  if (!from_user_id && !from_contact_id) {
    return jsonResponse({ error: 'from_user_id or from_contact_id is required' }, 400)
  }
  if (from_user_id && from_contact_id) {
    return jsonResponse({ error: 'only one of from_user_id, from_contact_id is allowed' }, 400)
  }
  if (!to_user_id && !to_contact_id) {
    return jsonResponse({ error: 'to_user_id or to_contact_id is required' }, 400)
  }
  if (to_user_id && to_contact_id) {
    return jsonResponse({ error: 'only one of to_user_id, to_contact_id is allowed' }, 400)
  }

  // Caller must be one of the parties
  const callerIsFrom = from_user_id === callerUserId
  const callerIsTo = to_user_id === callerUserId
  if (!callerIsFrom && !callerIsTo) {
    return jsonResponse({ error: 'Forbidden: you must be one of the parties' }, 403)
  }

  // --- FIFO settlement attribution ---
  // Settlement direction convention:
  //   from = creditor (the party that is owed money)
  //   to   = debtor   (the party that owes money)
  // This is the OPPOSITE of expense_split direction (from=debtor, to=creditor).
  await applyFifo(supabase, {
    creditorUserId: from_user_id ?? null,
    creditorContactId: from_contact_id ?? null,
    debtorUserId: to_user_id ?? null,
    debtorContactId: to_contact_id ?? null,
    amount,
    tagId: tag_id ?? null,
    expenseId: expense_id ?? null,
  })

  // --- Write audit ledger entry ---
  const { data: entry, error: insertError } = await supabase
    .from('ledger_entries')
    .insert({
      from_user_id: from_user_id ?? null,
      from_contact_id: from_contact_id ?? null,
      to_user_id: to_user_id ?? null,
      to_contact_id: to_contact_id ?? null,
      amount,
      currency: 'INR',
      entry_type: type,
      created_by_user_id: callerUserId,
      note: note ?? null,
    })
    .select('id')
    .single()

  if (insertError) {
    return jsonResponse({ error: 'Failed to record settlement', details: insertError.message }, 500)
  }

  return jsonResponse({ success: true, entry_id: entry.id })
})
