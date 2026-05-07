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

interface Transfer {
  from_user_id?: string | null
  from_contact_id?: string | null
  to_user_id?: string | null
  to_contact_id?: string | null
  amount: number
}

// Shared FIFO logic — identical to record-settlement but called per-transfer.
// creditor = person being paid (to_* in the transfer)
// debtor   = person paying    (from_* in the transfer)
async function applyFifo(
  supabase: ReturnType<typeof createClient>,
  opts: {
    creditorUserId: string | null
    creditorContactId: string | null
    debtorUserId: string | null
    debtorContactId: string | null
    amount: number
    tagId: string
  },
): Promise<void> {
  const { creditorUserId, creditorContactId, debtorUserId, debtorContactId, amount, tagId } = opts

  // Expenses where creditor is payer, scoped to this tag
  let expQuery = supabase
    .from('expenses')
    .select('id')
    .is('deleted_at', null)
    .eq('tag_id', tagId)

  if (creditorUserId) {
    expQuery = expQuery.eq('paid_by_user_id', creditorUserId)
  } else if (creditorContactId) {
    expQuery = expQuery.eq('paid_by_contact_id', creditorContactId)
  } else {
    return
  }

  const { data: expRows, error: expError } = await expQuery
  if (expError || !expRows || expRows.length === 0) return

  const expenseIds = expRows.map((e: { id: string }) => e.id)

  // Debtor's shares in those expenses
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

  // Sort oldest first (FIFO)
  shares.sort((a: any, b: any) =>
    new Date(a.expenses.expense_date).getTime() - new Date(b.expenses.expense_date).getTime()
  )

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
  let body: { transfers: Transfer[]; tag_id: string }
  try {
    body = await req.json()
  } catch {
    return jsonResponse({ error: 'Invalid JSON body' }, 400)
  }

  const { transfers, tag_id } = body

  if (!tag_id) {
    return jsonResponse({ error: 'tag_id is required' }, 400)
  }

  if (!Array.isArray(transfers) || transfers.length === 0) {
    return jsonResponse({ error: 'transfers must be a non-empty array' }, 400)
  }

  // Validate each transfer
  for (const t of transfers) {
    if (typeof t.amount !== 'number' || t.amount <= 0) {
      return jsonResponse({ error: 'Each transfer must have a positive amount' }, 400)
    }
    const hasFrom = !!(t.from_user_id || t.from_contact_id)
    const hasTo = !!(t.to_user_id || t.to_contact_id)
    if (!hasFrom || !hasTo) {
      return jsonResponse({ error: 'Each transfer must have a from and a to party' }, 400)
    }
    if (t.from_user_id && t.from_contact_id) {
      return jsonResponse({ error: 'Each transfer must have exactly one from party' }, 400)
    }
    if (t.to_user_id && t.to_contact_id) {
      return jsonResponse({ error: 'Each transfer must have exactly one to party' }, 400)
    }
  }

  // Caller must appear in at least one transfer
  const callerInvolved = transfers.some(
    (t) => t.from_user_id === callerUserId || t.to_user_id === callerUserId,
  )
  if (!callerInvolved) {
    return jsonResponse({ error: 'Forbidden: you must be a party in at least one transfer' }, 403)
  }

  // --- Apply FIFO per transfer ---
  // Transfer direction: from = debtor (paying), to = creditor (receiving).
  await Promise.all(
    transfers.map((t) =>
      applyFifo(supabase, {
        creditorUserId: t.to_user_id ?? null,
        creditorContactId: t.to_contact_id ?? null,
        debtorUserId: t.from_user_id ?? null,
        debtorContactId: t.from_contact_id ?? null,
        amount: t.amount,
        tagId: tag_id,
      })
    )
  )

  // --- Batch insert audit ledger entries ---
  const rows = transfers.map((t) => ({
    from_user_id: t.from_user_id ?? null,
    from_contact_id: t.from_contact_id ?? null,
    to_user_id: t.to_user_id ?? null,
    to_contact_id: t.to_contact_id ?? null,
    amount: t.amount,
    currency: 'INR',
    entry_type: 'settlement',
    created_by_user_id: callerUserId,
  }))

  const { data: inserted, error: insertError } = await supabase
    .from('ledger_entries')
    .insert(rows)
    .select('id')

  if (insertError) {
    return jsonResponse({ error: 'Failed to write settlement entries', details: insertError.message }, 500)
  }

  return jsonResponse({
    success: true,
    entry_ids: (inserted ?? []).map((r: { id: string }) => r.id),
  })
})
