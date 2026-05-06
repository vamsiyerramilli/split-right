-- Allow a contact (non-registered user) to be the payer on an expense.
-- paid_by_user_id becomes nullable; exactly one of the two payer columns must be set.

ALTER TABLE expenses ALTER COLUMN paid_by_user_id DROP NOT NULL;

ALTER TABLE expenses
  ADD COLUMN paid_by_contact_id uuid REFERENCES user_contacts(id);

-- Exactly one payer field must be non-null
ALTER TABLE expenses
  ADD CONSTRAINT expenses_paid_by_xor
  CHECK (num_nonnulls(paid_by_user_id, paid_by_contact_id) = 1);
