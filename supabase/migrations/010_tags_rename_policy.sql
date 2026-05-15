-- Allow tag creators to rename their own tags.
-- The original migration blocked all UPDATE/DELETE on tags; this adds
-- a narrow UPDATE policy scoped to the tag's creator.

CREATE POLICY "tags: creator can rename"
    ON tags
    FOR UPDATE
    USING  (created_by_user_id = auth.uid())
    WITH CHECK (created_by_user_id = auth.uid());
