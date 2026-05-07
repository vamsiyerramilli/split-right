-- ============================================================
-- SplitRight seed data — covers all test scenarios for FIFO
-- Run with: supabase db query --linked --file supabase/seed.sql
-- ============================================================
--
-- Expected balances after seeding:
--   Alice   : owes me ₹1,200   (3 untagged expenses — FIFO test)
--   Bob     : owes me ₹1,500   (₹1,000 Goa + ₹1,000 untagged − ₹500 I owe Bob)
--   Charlie : owes me ₹1,000   (Goa only)
--   Dave    : I owe  ₹600      (Dave paid, I have a share)
--   Net balance : +₹3,100
--   Goa tag     : +₹1,500 net owed to me
-- ============================================================

DO $$
DECLARE
  me          uuid := 'a2ccfe0b-951d-455b-a57f-d6b344105dcd';

  -- contacts
  alice_id    uuid;
  bob_id      uuid;
  charlie_id  uuid;
  dave_id     uuid;

  -- tags
  goa_id      uuid;

  -- expenses
  exp_a1      uuid;   -- Dinner, me paid ₹1000, Alice ₹500  (2024-01-15)
  exp_a2      uuid;   -- Auto, me paid ₹800,   Alice ₹400   (2024-02-20)
  exp_a3      uuid;   -- Coffee, me paid ₹600, Alice ₹300   (2024-03-10)
  exp_b1      uuid;   -- Hotel Goa, me paid ₹3000 (Goa)     (2024-04-01)
  exp_b2      uuid;   -- Water Sports, Bob paid ₹1500 (Goa)  (2024-04-05)
  exp_c1      uuid;   -- Lunch, me paid ₹2000, Bob ₹1000    (2024-01-05)
  exp_d1      uuid;   -- Pharmacy, Dave paid ₹1200, me ₹600  (2024-02-10)

  sid         uuid;   -- scratch share_id for FK in ledger_entries

BEGIN
  -- ── 1. Wipe existing data (order: children before parents) ──────────────
  TRUNCATE ledger_entries, expense_shares, expenses, tags, user_contacts RESTART IDENTITY CASCADE;

  -- ── 2. Contacts ──────────────────────────────────────────────────────────
  INSERT INTO user_contacts (owner_user_id, display_name) VALUES (me, 'Alice')   RETURNING id INTO alice_id;
  INSERT INTO user_contacts (owner_user_id, display_name) VALUES (me, 'Bob')     RETURNING id INTO bob_id;
  INSERT INTO user_contacts (owner_user_id, display_name) VALUES (me, 'Charlie') RETURNING id INTO charlie_id;
  INSERT INTO user_contacts (owner_user_id, display_name) VALUES (me, 'Dave')    RETURNING id INTO dave_id;

  -- ── 3. Tags ───────────────────────────────────────────────────────────────
  INSERT INTO tags (name, created_by_user_id) VALUES ('Goa Trip', me) RETURNING id INTO goa_id;

  -- ════════════════════════════════════════════════════════════════════════
  -- SCENARIO A: FIFO with Alice (3 untagged, different dates)
  -- Settle ₹600 → should clear exp_a1 (₹500) + ₹100 from exp_a2
  -- ════════════════════════════════════════════════════════════════════════

  -- A1: Dinner (2024-01-15)
  INSERT INTO expenses (paid_by_user_id, title, total_amount, currency, split_type, expense_date, created_by_user_id)
    VALUES (me, 'Dinner at MG Road', 1000, 'INR', 'amount', '2024-01-15', me)
    RETURNING id INTO exp_a1;
  INSERT INTO expense_shares (expense_id, contact_id, share_amount) VALUES (exp_a1, alice_id, 500) RETURNING id INTO sid;
  INSERT INTO ledger_entries (from_contact_id, to_user_id, amount, currency, entry_type, expense_id, expense_share_id, created_by_user_id)
    VALUES (alice_id, me, 500, 'INR', 'expense_split', exp_a1, sid, me);
  INSERT INTO expense_shares (expense_id, user_id, share_amount) VALUES (exp_a1, me, 500);

  -- A2: Auto rickshaw (2024-02-20)
  INSERT INTO expenses (paid_by_user_id, title, total_amount, currency, split_type, expense_date, created_by_user_id)
    VALUES (me, 'Auto Rickshaw', 800, 'INR', 'amount', '2024-02-20', me)
    RETURNING id INTO exp_a2;
  INSERT INTO expense_shares (expense_id, contact_id, share_amount) VALUES (exp_a2, alice_id, 400) RETURNING id INTO sid;
  INSERT INTO ledger_entries (from_contact_id, to_user_id, amount, currency, entry_type, expense_id, expense_share_id, created_by_user_id)
    VALUES (alice_id, me, 400, 'INR', 'expense_split', exp_a2, sid, me);
  INSERT INTO expense_shares (expense_id, user_id, share_amount) VALUES (exp_a2, me, 400);

  -- A3: Coffee (2024-03-10)
  INSERT INTO expenses (paid_by_user_id, title, total_amount, currency, split_type, expense_date, created_by_user_id)
    VALUES (me, 'Coffee', 600, 'INR', 'amount', '2024-03-10', me)
    RETURNING id INTO exp_a3;
  INSERT INTO expense_shares (expense_id, contact_id, share_amount) VALUES (exp_a3, alice_id, 300) RETURNING id INTO sid;
  INSERT INTO ledger_entries (from_contact_id, to_user_id, amount, currency, entry_type, expense_id, expense_share_id, created_by_user_id)
    VALUES (alice_id, me, 300, 'INR', 'expense_split', exp_a3, sid, me);
  INSERT INTO expense_shares (expense_id, user_id, share_amount) VALUES (exp_a3, me, 300);

  -- ════════════════════════════════════════════════════════════════════════
  -- SCENARIO B: Goa Trip (tag) — me + Bob + Charlie
  -- B1: me paid ₹3,000 → Bob ₹1,000, Charlie ₹1,000, me ₹1,000
  -- B2: Bob paid ₹1,500 → me ₹500, Charlie ₹500, Bob ₹500
  -- Net in Goa: Bob owes me ₹500, Charlie owes me ₹1,000
  -- Suggested settlement: Bob pays me ₹500, Charlie pays me ₹1,000
  -- ════════════════════════════════════════════════════════════════════════

  -- B1: Hotel Goa (2024-04-01)
  INSERT INTO expenses (paid_by_user_id, title, total_amount, currency, split_type, expense_date, tag_id, created_by_user_id)
    VALUES (me, 'Hotel Goa', 3000, 'INR', 'amount', '2024-04-01', goa_id, me)
    RETURNING id INTO exp_b1;
  INSERT INTO expense_shares (expense_id, contact_id, share_amount) VALUES (exp_b1, bob_id, 1000) RETURNING id INTO sid;
  INSERT INTO ledger_entries (from_contact_id, to_user_id, amount, currency, entry_type, expense_id, expense_share_id, created_by_user_id)
    VALUES (bob_id, me, 1000, 'INR', 'expense_split', exp_b1, sid, me);
  INSERT INTO expense_shares (expense_id, contact_id, share_amount) VALUES (exp_b1, charlie_id, 1000) RETURNING id INTO sid;
  INSERT INTO ledger_entries (from_contact_id, to_user_id, amount, currency, entry_type, expense_id, expense_share_id, created_by_user_id)
    VALUES (charlie_id, me, 1000, 'INR', 'expense_split', exp_b1, sid, me);
  INSERT INTO expense_shares (expense_id, user_id, share_amount) VALUES (exp_b1, me, 1000);

  -- B2: Water Sports Goa — Bob paid (2024-04-05)
  INSERT INTO expenses (paid_by_contact_id, title, total_amount, currency, split_type, expense_date, tag_id, created_by_user_id)
    VALUES (bob_id, 'Water Sports Goa', 1500, 'INR', 'amount', '2024-04-05', goa_id, me)
    RETURNING id INTO exp_b2;
  INSERT INTO expense_shares (expense_id, user_id, share_amount) VALUES (exp_b2, me, 500) RETURNING id INTO sid;
  INSERT INTO ledger_entries (from_user_id, to_contact_id, amount, currency, entry_type, expense_id, expense_share_id, created_by_user_id)
    VALUES (me, bob_id, 500, 'INR', 'expense_split', exp_b2, sid, me);
  INSERT INTO expense_shares (expense_id, contact_id, share_amount) VALUES (exp_b2, charlie_id, 500) RETURNING id INTO sid;
  INSERT INTO ledger_entries (from_contact_id, to_contact_id, amount, currency, entry_type, expense_id, expense_share_id, created_by_user_id)
    VALUES (charlie_id, bob_id, 500, 'INR', 'expense_split', exp_b2, sid, me);
  INSERT INTO expense_shares (expense_id, contact_id, share_amount) VALUES (exp_b2, bob_id, 500);

  -- ════════════════════════════════════════════════════════════════════════
  -- SCENARIO C: Bob also has an untagged debt
  -- C1: me paid ₹2,000, Bob owes ₹1,000 (no tag, 2024-01-05)
  -- Combined Bob: Goa ₹500 + untagged ₹1,000 = ₹1,500
  -- ════════════════════════════════════════════════════════════════════════

  INSERT INTO expenses (paid_by_user_id, title, total_amount, currency, split_type, expense_date, created_by_user_id)
    VALUES (me, 'Lunch', 2000, 'INR', 'amount', '2024-01-05', me)
    RETURNING id INTO exp_c1;
  INSERT INTO expense_shares (expense_id, contact_id, share_amount) VALUES (exp_c1, bob_id, 1000) RETURNING id INTO sid;
  INSERT INTO ledger_entries (from_contact_id, to_user_id, amount, currency, entry_type, expense_id, expense_share_id, created_by_user_id)
    VALUES (bob_id, me, 1000, 'INR', 'expense_split', exp_c1, sid, me);
  INSERT INTO expense_shares (expense_id, user_id, share_amount) VALUES (exp_c1, me, 1000);

  -- ════════════════════════════════════════════════════════════════════════
  -- SCENARIO D: I owe Dave (negative balance test)
  -- D1: Dave paid ₹1,200, I owe ₹600 (2024-02-10)
  -- ════════════════════════════════════════════════════════════════════════

  INSERT INTO expenses (paid_by_contact_id, title, total_amount, currency, split_type, expense_date, created_by_user_id)
    VALUES (dave_id, 'Pharmacy', 1200, 'INR', 'amount', '2024-02-10', me)
    RETURNING id INTO exp_d1;
  INSERT INTO expense_shares (expense_id, user_id, share_amount) VALUES (exp_d1, me, 600) RETURNING id INTO sid;
  INSERT INTO ledger_entries (from_user_id, to_contact_id, amount, currency, entry_type, expense_id, expense_share_id, created_by_user_id)
    VALUES (me, dave_id, 600, 'INR', 'expense_split', exp_d1, sid, me);
  INSERT INTO expense_shares (expense_id, contact_id, share_amount) VALUES (exp_d1, dave_id, 600);

END $$;
