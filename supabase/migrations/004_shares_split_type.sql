-- Replace split_type CHECK: remove 'equal', add 'shares'
-- The original constraint was auto-named by Postgres; find and drop it dynamically.
DO $$
DECLARE
  cname text;
BEGIN
  SELECT conname INTO cname
  FROM pg_constraint
  WHERE conrelid = 'expenses'::regclass
    AND contype = 'c'
    AND pg_get_constraintdef(oid) LIKE '%split_type%';

  IF cname IS NOT NULL THEN
    EXECUTE format('ALTER TABLE expenses DROP CONSTRAINT %I', cname);
  END IF;
END $$;

ALTER TABLE expenses ADD CONSTRAINT expenses_split_type_check
  CHECK (split_type IN ('percentage', 'amount', 'shares'));
