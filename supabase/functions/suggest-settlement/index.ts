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

function partyKey(userId: string | null | undefined, contactId: string | null | undefined): string | null {
  if (userId) return `u:${userId}`
  if (contactId) return `c:${contactId}`
  return null
}

interface Transfer {
  from_user_id: string | null
  from_contact_id: string | null
  to_user_id: string | null
  to_contact_id: string | null
  amount: number
}

function minimumCashFlow(net: Map<string, number>): Transfer[] {
  const entries = [...net.entries()]
    .filter(([, v]) => Math.abs(v) >= 0.01)
    .map(([k, v]) => [k, v] as [string, number])

  entries.sort((a, b) => a[1] - b[1]) // ascending: most indebted first

  const transfers: Transfer[] = []
  let lo = 0
  let hi = entries.length - 1

  while (lo < hi) {
    const debtorKey = entries[lo][0]
    const debtAmt = entries[lo][1]   // negative
    const creditorKey = entries[hi][0]
    const creditAmt = entries[hi][1] // positive

    const settle = Math.min(-debtAmt, creditAmt)

    if (settle >= 0.01) {
      transfers.push({
        from_user_id: debtorKey.startsWith('u:') ? debtorKey.slice(2) : null,
        from_contact_id: debtorKey.startsWith('c:') ? debtorKey.slice(2) : null,
        to_user_id: creditorKey.startsWith('u:') ? creditorKey.slice(2) : null,
        to_contact_id: creditorKey.startsWith('c:') ? creditorKey.slice(2) : null,
        amount: Math.round(settle * 100) / 100,
      })
    }

    entries[lo][1] += settle
    entries[hi][1] -= settle

    if (Math.abs(entries[lo][1]) < 0.01) lo++
    if (Math.abs(entries[hi][1]) < 0.01) hi--
  }

  return transfers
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

  // --- Parse body ---
  let body: { tag_id: string }
  try {
    body = await req.json()
  } catch {
    return jsonResponse({ error: 'Invalid JSON body' }, 400)
  }

  const { tag_id } = body
  if (!tag_id) {
    return jsonResponse({ error: 'tag_id is required' }, 400)
  }

  // --- Verify tag exists ---
  const { data: tag, error: tagError } = await supabase
    .from('tags')
    .select('id')
    .eq('id', tag_id)
    .single()

  if (tagError || !tag) {
    return jsonResponse({ error: 'Tag not found' }, 404)
  }

  // --- Fetch expense IDs for this tag ---
  const { data: expenses, error: expError } = await supabase
    .from('expenses')
    .select('id, paid_by_user_id, paid_by_contact_id')
    .eq('tag_id', tag_id)
    .is('deleted_at', null)

  if (expError) {
    return jsonResponse({ error: 'Failed to fetch expenses' }, 500)
  }

  if (!expenses || expenses.length === 0) {
    return jsonResponse({ transfers: [] })
  }

  const expenseIds = expenses.map((e: { id: string }) => e.id)

  // Build payer lookup: expense_id → payer key
  const payerByExpenseId = new Map<string, string>()
  for (const e of expenses) {
    const key = partyKey(e.paid_by_user_id, e.paid_by_contact_id)
    if (key) payerByExpenseId.set(e.id, key)
  }

  // --- Fetch all non-deleted expense_shares for these expenses ---
  const { data: shares, error: sharesError } = await supabase
    .from('expense_shares')
    .select('expense_id, user_id, contact_id, share_amount, settled_amount')
    .in('expense_id', expenseIds)
    .is('deleted_at', null)

  if (sharesError) {
    return jsonResponse({ error: 'Failed to fetch shares' }, 500)
  }

  // --- Compute net balances from outstanding amounts ---
  // outstanding = share_amount - settled_amount (FIFO already applied)
  // payer += outstanding (owed to them), participant -= outstanding (they owe)
  const net = new Map<string, number>()

  for (const share of (shares ?? [])) {
    const outstanding = (share.share_amount as number) - (share.settled_amount as number)
    if (outstanding < 0.01) continue

    const payerKey = payerByExpenseId.get(share.expense_id as string)
    const participantKey = partyKey(share.user_id, share.contact_id)
    if (!payerKey || !participantKey) continue

    // Skip self-shares (payer included themselves — contributes nothing to net)
    if (payerKey === participantKey) continue

    net.set(payerKey, (net.get(payerKey) ?? 0) + outstanding)
    net.set(participantKey, (net.get(participantKey) ?? 0) - outstanding)
  }

  const transfers = minimumCashFlow(net)

  return jsonResponse({ transfers })
})
