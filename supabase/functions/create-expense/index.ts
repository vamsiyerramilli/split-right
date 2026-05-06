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

interface ShareInput {
  user_id?: string | null
  contact_id?: string | null
  share_amount: number
  share_percentage?: number | null
}

interface CreateExpenseRequest {
  paid_by_user_id?: string | null
  paid_by_contact_id?: string | null
  title: string
  total_amount: number
  currency?: string
  split_type: string
  expense_date: string
  notes?: string | null
  tag_id?: string | null
  shares: ShareInput[]
}

serve(async (req) => {
  // Handle CORS preflight
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  // Only accept POST
  if (req.method !== 'POST') {
    return jsonResponse({ error: 'Method not allowed' }, 405)
  }

  // --- Auth: extract and verify JWT ---
  const authHeader = req.headers.get('Authorization')
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    return jsonResponse({ error: 'Missing or invalid Authorization header' }, 401)
  }
  const jwt = authHeader.replace('Bearer ', '')

  const supabaseUrl = Deno.env.get('SUPABASE_URL')!
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!

  // Use anon client just to verify the JWT
  const anonClient = createClient(supabaseUrl, Deno.env.get('SUPABASE_ANON_KEY') ?? serviceRoleKey)
  const { data: { user }, error: authError } = await anonClient.auth.getUser(jwt)
  if (authError || !user) {
    return jsonResponse({ error: 'Unauthorized' }, 401)
  }
  const callerUid = user.id

  // Service-role client for all writes (bypasses RLS)
  const supabase = createClient(supabaseUrl, serviceRoleKey)

  // --- Parse request body ---
  let body: CreateExpenseRequest
  try {
    body = await req.json()
  } catch {
    return jsonResponse({ error: 'Invalid JSON body' }, 400)
  }

  const {
    paid_by_user_id = null,
    paid_by_contact_id = null,
    title,
    total_amount,
    currency = 'INR',
    split_type,
    expense_date,
    notes = null,
    tag_id = null,
    shares,
  } = body

  // --- Validation ---

  // 1. Exactly one payer field must be provided
  const hasPaidByUser = !!paid_by_user_id
  const hasPaidByContact = !!paid_by_contact_id
  if (hasPaidByUser === hasPaidByContact) {
    return jsonResponse({ error: 'Provide exactly one of paid_by_user_id or paid_by_contact_id' }, 400)
  }

  // 2. Required fields
  if (!title || typeof title !== 'string' || title.trim() === '') {
    return jsonResponse({ error: 'title is required' }, 400)
  }
  if (typeof total_amount !== 'number' || total_amount <= 0) {
    return jsonResponse({ error: 'total_amount must be a positive number' }, 400)
  }
  if (!expense_date || typeof expense_date !== 'string') {
    return jsonResponse({ error: 'expense_date is required' }, 400)
  }

  // 3. split_type validation
  const validSplitTypes = ['percentage', 'amount', 'shares']
  if (!split_type || !validSplitTypes.includes(split_type)) {
    return jsonResponse({ error: `split_type must be one of: ${validSplitTypes.join(', ')}` }, 400)
  }

  // 4. shares validation
  if (!Array.isArray(shares) || shares.length === 0) {
    return jsonResponse({ error: 'shares must be a non-empty array' }, 400)
  }

  for (let i = 0; i < shares.length; i++) {
    const share = shares[i]
    const hasUser = share.user_id != null && share.user_id !== ''
    const hasContact = share.contact_id != null && share.contact_id !== ''

    if (hasUser && hasContact) {
      return jsonResponse({ error: `shares[${i}]: provide exactly one of user_id or contact_id, not both` }, 400)
    }
    if (!hasUser && !hasContact) {
      return jsonResponse({ error: `shares[${i}]: must have exactly one of user_id or contact_id` }, 400)
    }

    if (typeof share.share_amount !== 'number' || share.share_amount <= 0) {
      return jsonResponse({ error: `shares[${i}]: share_amount must be a positive number` }, 400)
    }
  }

  // 5. Sum of share_amount must equal total_amount within ±0.01
  const shareSum = shares.reduce((acc, s) => acc + s.share_amount, 0)
  if (Math.abs(shareSum - total_amount) > 0.01) {
    return jsonResponse({
      error: `Sum of share_amount (${shareSum.toFixed(2)}) must equal total_amount (${total_amount.toFixed(2)}) within ±0.01`,
    }, 400)
  }

  // --- Write 1: INSERT into expenses ---
  const { data: expenseData, error: expenseError } = await supabase
    .from('expenses')
    .insert({
      paid_by_user_id: paid_by_user_id || null,
      paid_by_contact_id: paid_by_contact_id || null,
      title: title.trim(),
      total_amount,
      currency,
      split_type,
      expense_date,
      notes,
      tag_id: tag_id || null,
      created_by_user_id: callerUid,
    })
    .select('id')
    .single()

  if (expenseError || !expenseData) {
    console.error('Error inserting expense:', expenseError)
    return jsonResponse({ error: 'Failed to create expense' }, 500)
  }

  const expense_id = expenseData.id

  // --- Write 2: INSERT all expense_shares ---
  const sharesPayload = shares.map((share) => ({
    expense_id,
    user_id: share.user_id || null,
    contact_id: share.contact_id || null,
    share_amount: share.share_amount,
    share_percentage: share.share_percentage ?? null,
  }))

  const { data: insertedShares, error: sharesError } = await supabase
    .from('expense_shares')
    .insert(sharesPayload)
    .select('id, user_id, contact_id, share_amount')

  if (sharesError || !insertedShares) {
    console.error('Error inserting expense_shares:', sharesError)
    return jsonResponse({ error: 'Failed to create expense shares' }, 500)
  }

  // --- Write 3: INSERT ledger_entries for non-payer participants ---
  const ledgerPayload = insertedShares
    .filter((share) => {
      // Skip the payer's own share — no debt owed to yourself
      if (paid_by_user_id && share.user_id === paid_by_user_id) return false
      if (paid_by_contact_id && share.contact_id === paid_by_contact_id) return false
      return true
    })
    .map((share) => ({
      from_user_id: share.user_id || null,
      from_contact_id: share.contact_id || null,
      to_user_id: paid_by_user_id || null,
      to_contact_id: paid_by_contact_id || null,
      amount: share.share_amount,
      currency,
      entry_type: 'expense_split',
      expense_id,
      expense_share_id: share.id,
      created_by_user_id: callerUid,
    }))

  if (ledgerPayload.length > 0) {
    const { error: ledgerError } = await supabase
      .from('ledger_entries')
      .insert(ledgerPayload)

    if (ledgerError) {
      console.error('Error inserting ledger_entries:', ledgerError)
      return jsonResponse({ error: 'Failed to create ledger entries' }, 500)
    }
  }

  return jsonResponse({ expense_id })
})
