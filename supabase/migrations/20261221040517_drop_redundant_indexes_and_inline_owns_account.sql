-- =============================================================================
-- Drop 4 redundant left-prefix B-tree indexes & eliminate public.owns_account
-- =============================================================================
-- 1. Redundant left-prefix indexes (query-composite-indexes):
--    - idx_customers_agent_id           covered by idx_customers_agent_name_id(agent_id, name, id)
--    - idx_account_identities_agent_id  covered by idx_account_identities_agent_type_id(agent_id, account_type, id)
--    - idx_rd_ledger_summary_agent      covered by idx_rd_ledger_summary_agent_rd(agent_id, rd_id)
--    - idx_rd_transactions_rd_id        covered by idx_rd_transactions_rd_paid_date(rd_id, paid_date)
--
-- 2. Inline account-ownership check in RLS WITH CHECK policies so
--    public.owns_account(uuid) is no longer exposed as a SECURITY DEFINER RPC
--    to authenticated (/rest/v1/rpc/owns_account). Because public.account_identities
--    already allows agents to SELECT their own rows (and admins to SELECT all rows),
--    the unified EXISTS check is semantically identical without SECURITY DEFINER.
-- =============================================================================

-- 1. Drop redundant left-prefix indexes
DROP INDEX IF EXISTS public.idx_customers_agent_id;
DROP INDEX IF EXISTS public.idx_account_identities_agent_id;
DROP INDEX IF EXISTS public.idx_rd_ledger_summary_agent;
DROP INDEX IF EXISTS public.idx_rd_transactions_rd_id;

-- 2. Rewrite the 10 INSERT/UPDATE policies that called public.owns_account(...)

-- deposit_extensions
DROP POLICY IF EXISTS "Agents insert own deposit extensions" ON public.deposit_extensions;
CREATE POLICY "Agents insert own deposit extensions"
  ON public.deposit_extensions FOR INSERT TO authenticated
  WITH CHECK (
    (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()))
    AND EXISTS (
      SELECT 1 FROM public.account_identities ai
      WHERE ai.id = deposit_extensions.account_id
        AND ai.agent_id = deposit_extensions.agent_id
    )
  );

DROP POLICY IF EXISTS "Agents update own deposit extensions" ON public.deposit_extensions;
CREATE POLICY "Agents update own deposit extensions"
  ON public.deposit_extensions FOR UPDATE TO authenticated
  USING (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()))
  WITH CHECK (
    (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()))
    AND EXISTS (
      SELECT 1 FROM public.account_identities ai
      WHERE ai.id = deposit_extensions.account_id
        AND ai.agent_id = deposit_extensions.agent_id
    )
  );

-- rd_fee_absorptions
DROP POLICY IF EXISTS "Agents write own rd fee absorptions" ON public.rd_fee_absorptions;
CREATE POLICY "Agents write own rd fee absorptions"
  ON public.rd_fee_absorptions FOR INSERT TO authenticated
  WITH CHECK (
    (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()))
    AND EXISTS (
      SELECT 1 FROM public.account_identities ai
      WHERE ai.id = rd_fee_absorptions.rd_id
        AND ai.agent_id = rd_fee_absorptions.agent_id
    )
  );

DROP POLICY IF EXISTS "Agents update own rd fee absorptions" ON public.rd_fee_absorptions;
CREATE POLICY "Agents update own rd fee absorptions"
  ON public.rd_fee_absorptions FOR UPDATE TO authenticated
  USING (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()))
  WITH CHECK (
    (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()))
    AND EXISTS (
      SELECT 1 FROM public.account_identities ai
      WHERE ai.id = rd_fee_absorptions.rd_id
        AND ai.agent_id = rd_fee_absorptions.agent_id
    )
  );

-- rd_ledger_summary
DROP POLICY IF EXISTS "Agents insert own rd ledger summary" ON public.rd_ledger_summary;
CREATE POLICY "Agents insert own rd ledger summary"
  ON public.rd_ledger_summary FOR INSERT TO authenticated
  WITH CHECK (
    (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()))
    AND EXISTS (
      SELECT 1 FROM public.account_identities ai
      WHERE ai.id = rd_ledger_summary.rd_id
        AND ai.agent_id = rd_ledger_summary.agent_id
    )
  );

DROP POLICY IF EXISTS "Agents update own rd ledger summary" ON public.rd_ledger_summary;
CREATE POLICY "Agents update own rd ledger summary"
  ON public.rd_ledger_summary FOR UPDATE TO authenticated
  USING (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()))
  WITH CHECK (
    (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()))
    AND EXISTS (
      SELECT 1 FROM public.account_identities ai
      WHERE ai.id = rd_ledger_summary.rd_id
        AND ai.agent_id = rd_ledger_summary.agent_id
    )
  );

-- rd_po_deposits
DROP POLICY IF EXISTS "Agents write own rd po deposits" ON public.rd_po_deposits;
CREATE POLICY "Agents write own rd po deposits"
  ON public.rd_po_deposits FOR INSERT TO authenticated
  WITH CHECK (
    (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()))
    AND EXISTS (
      SELECT 1 FROM public.account_identities ai
      WHERE ai.id = rd_po_deposits.rd_id
        AND ai.agent_id = rd_po_deposits.agent_id
    )
  );

DROP POLICY IF EXISTS "Agents update own rd po deposits" ON public.rd_po_deposits;
CREATE POLICY "Agents update own rd po deposits"
  ON public.rd_po_deposits FOR UPDATE TO authenticated
  USING (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()))
  WITH CHECK (
    (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()))
    AND EXISTS (
      SELECT 1 FROM public.account_identities ai
      WHERE ai.id = rd_po_deposits.rd_id
        AND ai.agent_id = rd_po_deposits.agent_id
    )
  );

-- rd_transactions
DROP POLICY IF EXISTS "Agents insert own rd transactions" ON public.rd_transactions;
CREATE POLICY "Agents insert own rd transactions"
  ON public.rd_transactions FOR INSERT TO authenticated
  WITH CHECK (
    (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()))
    AND EXISTS (
      SELECT 1 FROM public.account_identities ai
      WHERE ai.id = rd_transactions.rd_id
        AND ai.agent_id = rd_transactions.agent_id
    )
  );

DROP POLICY IF EXISTS "Agents update own rd transactions" ON public.rd_transactions;
CREATE POLICY "Agents update own rd transactions"
  ON public.rd_transactions FOR UPDATE TO authenticated
  USING (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()))
  WITH CHECK (
    (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()))
    AND EXISTS (
      SELECT 1 FROM public.account_identities ai
      WHERE ai.id = rd_transactions.rd_id
        AND ai.agent_id = rd_transactions.agent_id
    )
  );

-- 3. Drop the now-unused public.owns_account SECURITY DEFINER helper
DROP FUNCTION IF EXISTS public.owns_account(UUID);
