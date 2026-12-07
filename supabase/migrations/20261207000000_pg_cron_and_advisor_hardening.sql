-- =======================================================================================
-- Postfolio: pg_cron Log Retention & Supabase Advisor Hardening
-- =======================================================================================
-- 1. Enables `pg_cron` and schedules a weekly prune of `public.app_error_logs` older than
--    60 days (keeping `public.admin_audit_logs` indefinitely).
-- 2. Marks `public.is_admin()` as `STABLE` and validates `p_mode` in
--    `private.can_access_agent`, resolving `supabase db lint` volatility/unused-param
--    warnings.
-- 3. Resolves Supabase Performance Advisor findings:
--    - Adds missing foreign-key indexes on `app_error_logs(agent_id)` and
--      `admin_audit_logs(admin_id)`.
--    - Drops duplicate index `idx_user_roles_user_id` (identical to
--      `user_roles_user_id_role_key` on `(user_id, role)`).
--    - Wraps `auth.uid()` and `public.is_admin()` in scalar subqueries (`InitPlan`) and
--      scopes all 30 `public` RLS policies `TO authenticated`.
-- =======================================================================================

-- ---------------------------------------------------------------------------------------
-- 1. pg_cron Extension & Weekly app_error_logs Retention (> 60 days)
-- ---------------------------------------------------------------------------------------
CREATE EXTENSION IF NOT EXISTS pg_cron WITH SCHEMA pg_catalog;

CREATE OR REPLACE FUNCTION private.prune_app_error_logs(
  p_retention INTERVAL DEFAULT INTERVAL '60 days'
)
RETURNS BIGINT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, private
AS $$
DECLARE
  v_deleted BIGINT;
BEGIN
  IF p_retention IS NULL OR p_retention <= INTERVAL '0 seconds' THEN
    RAISE EXCEPTION 'p_retention must be a positive interval'
      USING ERRCODE = 'invalid_parameter_value';
  END IF;

  DELETE FROM public.app_error_logs
  WHERE created_at < now() - p_retention;

  GET DIAGNOSTICS v_deleted = ROW_COUNT;
  RETURN v_deleted;
END;
$$;

REVOKE ALL ON FUNCTION private.prune_app_error_logs(INTERVAL) FROM PUBLIC, anon, authenticated;

DO $$
DECLARE
  v_job_id BIGINT;
BEGIN
  SELECT jobid INTO v_job_id
  FROM cron.job
  WHERE jobname = 'prune-app-error-logs-weekly';

  IF v_job_id IS NOT NULL THEN
    PERFORM cron.unschedule(v_job_id);
  END IF;

  PERFORM cron.schedule(
    'prune-app-error-logs-weekly',
    '0 3 * * 0',
    'SELECT private.prune_app_error_logs();'
  );
END $$;

-- ---------------------------------------------------------------------------------------
-- 2. Function Volatility & Lint Fixes (`public.is_admin`, `private.can_access_agent`)
-- ---------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1 FROM public.user_roles
    WHERE user_id = auth.uid() AND role = 'admin'
  );
END;
$$;

REVOKE ALL ON FUNCTION public.is_admin() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_admin() TO authenticated;

CREATE OR REPLACE FUNCTION private.can_access_agent(
  p_target_agent_id UUID,
  p_mode TEXT DEFAULT 'read'
)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, private
AS $$
BEGIN
  IF p_mode IS NULL OR p_mode NOT IN ('read', 'write') THEN
    RETURN FALSE;
  END IF;
  IF auth.uid() IS NULL OR p_target_agent_id IS NULL THEN
    RETURN FALSE;
  END IF;
  IF auth.uid() = p_target_agent_id THEN
    RETURN TRUE;
  END IF;
  RETURN public.is_admin();
END;
$$;

REVOKE ALL ON FUNCTION private.can_access_agent(UUID, TEXT) FROM PUBLIC, anon, authenticated;

-- ---------------------------------------------------------------------------------------
-- 3. Index Hygiene (Unindexed FKs & Duplicate Index Removal)
-- ---------------------------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS idx_app_error_logs_agent_id
  ON public.app_error_logs (agent_id);

CREATE INDEX IF NOT EXISTS idx_admin_audit_logs_admin_id
  ON public.admin_audit_logs (admin_id);

-- Exact non-unique duplicate of `user_roles_user_id_role_key` on `(user_id, role)`.
DROP INDEX IF EXISTS public.idx_user_roles_user_id;

-- ---------------------------------------------------------------------------------------
-- 4. RLS InitPlan Optimization (`(SELECT auth.uid())`, `(SELECT public.is_admin())`)
-- ---------------------------------------------------------------------------------------

-- account_identities
DROP POLICY IF EXISTS "Agents can manage own account identities" ON public.account_identities;
CREATE POLICY "Agents can manage own account identities"
  ON public.account_identities FOR ALL TO authenticated
  USING (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()));

-- admin_audit_logs
DROP POLICY IF EXISTS "Admins can read admin audit logs" ON public.admin_audit_logs;
CREATE POLICY "Admins can read admin audit logs"
  ON public.admin_audit_logs FOR SELECT TO authenticated
  USING ((SELECT public.is_admin()));

-- agent_profiles
DROP POLICY IF EXISTS "Users can manage own profile" ON public.agent_profiles;
CREATE POLICY "Users can manage own profile"
  ON public.agent_profiles FOR ALL TO authenticated
  USING ((SELECT auth.uid()) = id OR (SELECT public.is_admin()));

-- app_error_logs
DROP POLICY IF EXISTS "Agents read own error logs" ON public.app_error_logs;
CREATE POLICY "Agents read own error logs"
  ON public.app_error_logs FOR SELECT TO authenticated
  USING (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()));

-- customers
DROP POLICY IF EXISTS "Agents can manage own customers" ON public.customers;
CREATE POLICY "Agents can manage own customers"
  ON public.customers FOR ALL TO authenticated
  USING (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()));

-- deposit_extensions
DROP POLICY IF EXISTS "Agents read own deposit extensions" ON public.deposit_extensions;
CREATE POLICY "Agents read own deposit extensions"
  ON public.deposit_extensions FOR SELECT TO authenticated
  USING (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()));

DROP POLICY IF EXISTS "Agents insert own deposit extensions" ON public.deposit_extensions;
CREATE POLICY "Agents insert own deposit extensions"
  ON public.deposit_extensions FOR INSERT TO authenticated
  WITH CHECK (
    (agent_id = (SELECT auth.uid()) AND public.owns_account(account_id))
    OR (
      (SELECT public.is_admin())
      AND EXISTS (
        SELECT 1 FROM public.account_identities ai
        WHERE ai.id = deposit_extensions.account_id
          AND ai.agent_id = deposit_extensions.agent_id
      )
    )
  );

DROP POLICY IF EXISTS "Agents update own deposit extensions" ON public.deposit_extensions;
CREATE POLICY "Agents update own deposit extensions"
  ON public.deposit_extensions FOR UPDATE TO authenticated
  USING (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()))
  WITH CHECK (
    (agent_id = (SELECT auth.uid()) AND public.owns_account(account_id))
    OR (
      (SELECT public.is_admin())
      AND EXISTS (
        SELECT 1 FROM public.account_identities ai
        WHERE ai.id = deposit_extensions.account_id
          AND ai.agent_id = deposit_extensions.agent_id
      )
    )
  );

DROP POLICY IF EXISTS "Agents delete own deposit extensions" ON public.deposit_extensions;
CREATE POLICY "Agents delete own deposit extensions"
  ON public.deposit_extensions FOR DELETE TO authenticated
  USING (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()));

-- nominees
DROP POLICY IF EXISTS "Agents can manage own nominees" ON public.nominees;
CREATE POLICY "Agents can manage own nominees"
  ON public.nominees FOR ALL TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.account_identities
      WHERE account_identities.id = nominees.account_id
        AND (account_identities.agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()))
    )
  );

-- one_time_deposits
DROP POLICY IF EXISTS "Agents can manage own one time deposits" ON public.one_time_deposits;
CREATE POLICY "Agents can manage own one time deposits"
  ON public.one_time_deposits FOR ALL TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.account_identities
      WHERE account_identities.id = one_time_deposits.id
        AND (account_identities.agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()))
    )
  );

-- rd_fee_absorptions
DROP POLICY IF EXISTS "Agents read own rd fee absorptions" ON public.rd_fee_absorptions;
CREATE POLICY "Agents read own rd fee absorptions"
  ON public.rd_fee_absorptions FOR SELECT TO authenticated
  USING (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()));

DROP POLICY IF EXISTS "Agents write own rd fee absorptions" ON public.rd_fee_absorptions;
CREATE POLICY "Agents write own rd fee absorptions"
  ON public.rd_fee_absorptions FOR INSERT TO authenticated
  WITH CHECK (
    (agent_id = (SELECT auth.uid()) AND public.owns_account(rd_id))
    OR (
      (SELECT public.is_admin())
      AND EXISTS (
        SELECT 1 FROM public.account_identities ai
        WHERE ai.id = rd_fee_absorptions.rd_id
          AND ai.agent_id = rd_fee_absorptions.agent_id
      )
    )
  );

DROP POLICY IF EXISTS "Agents update own rd fee absorptions" ON public.rd_fee_absorptions;
CREATE POLICY "Agents update own rd fee absorptions"
  ON public.rd_fee_absorptions FOR UPDATE TO authenticated
  USING (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()))
  WITH CHECK (
    (agent_id = (SELECT auth.uid()) AND public.owns_account(rd_id))
    OR (
      (SELECT public.is_admin())
      AND EXISTS (
        SELECT 1 FROM public.account_identities ai
        WHERE ai.id = rd_fee_absorptions.rd_id
          AND ai.agent_id = rd_fee_absorptions.agent_id
      )
    )
  );

DROP POLICY IF EXISTS "Agents delete own rd fee absorptions" ON public.rd_fee_absorptions;
CREATE POLICY "Agents delete own rd fee absorptions"
  ON public.rd_fee_absorptions FOR DELETE TO authenticated
  USING (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()));

-- rd_ledger_summary
DROP POLICY IF EXISTS "Agents read own rd ledger summary" ON public.rd_ledger_summary;
CREATE POLICY "Agents read own rd ledger summary"
  ON public.rd_ledger_summary FOR SELECT TO authenticated
  USING (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()));

DROP POLICY IF EXISTS "Agents insert own rd ledger summary" ON public.rd_ledger_summary;
CREATE POLICY "Agents insert own rd ledger summary"
  ON public.rd_ledger_summary FOR INSERT TO authenticated
  WITH CHECK (
    (agent_id = (SELECT auth.uid()) AND public.owns_account(rd_id))
    OR (
      (SELECT public.is_admin())
      AND EXISTS (
        SELECT 1 FROM public.account_identities ai
        WHERE ai.id = rd_ledger_summary.rd_id
          AND ai.agent_id = rd_ledger_summary.agent_id
      )
    )
  );

DROP POLICY IF EXISTS "Agents update own rd ledger summary" ON public.rd_ledger_summary;
CREATE POLICY "Agents update own rd ledger summary"
  ON public.rd_ledger_summary FOR UPDATE TO authenticated
  USING (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()))
  WITH CHECK (
    (agent_id = (SELECT auth.uid()) AND public.owns_account(rd_id))
    OR (
      (SELECT public.is_admin())
      AND EXISTS (
        SELECT 1 FROM public.account_identities ai
        WHERE ai.id = rd_ledger_summary.rd_id
          AND ai.agent_id = rd_ledger_summary.agent_id
      )
    )
  );

DROP POLICY IF EXISTS "Agents delete own rd ledger summary" ON public.rd_ledger_summary;
CREATE POLICY "Agents delete own rd ledger summary"
  ON public.rd_ledger_summary FOR DELETE TO authenticated
  USING (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()));

-- rd_po_deposits
DROP POLICY IF EXISTS "Agents read own rd po deposits" ON public.rd_po_deposits;
CREATE POLICY "Agents read own rd po deposits"
  ON public.rd_po_deposits FOR SELECT TO authenticated
  USING (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()));

DROP POLICY IF EXISTS "Agents write own rd po deposits" ON public.rd_po_deposits;
CREATE POLICY "Agents write own rd po deposits"
  ON public.rd_po_deposits FOR INSERT TO authenticated
  WITH CHECK (
    (agent_id = (SELECT auth.uid()) AND public.owns_account(rd_id))
    OR (
      (SELECT public.is_admin())
      AND EXISTS (
        SELECT 1 FROM public.account_identities ai
        WHERE ai.id = rd_po_deposits.rd_id
          AND ai.agent_id = rd_po_deposits.agent_id
      )
    )
  );

DROP POLICY IF EXISTS "Agents update own rd po deposits" ON public.rd_po_deposits;
CREATE POLICY "Agents update own rd po deposits"
  ON public.rd_po_deposits FOR UPDATE TO authenticated
  USING (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()))
  WITH CHECK (
    (agent_id = (SELECT auth.uid()) AND public.owns_account(rd_id))
    OR (
      (SELECT public.is_admin())
      AND EXISTS (
        SELECT 1 FROM public.account_identities ai
        WHERE ai.id = rd_po_deposits.rd_id
          AND ai.agent_id = rd_po_deposits.agent_id
      )
    )
  );

DROP POLICY IF EXISTS "Agents delete own rd po deposits" ON public.rd_po_deposits;
CREATE POLICY "Agents delete own rd po deposits"
  ON public.rd_po_deposits FOR DELETE TO authenticated
  USING (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()));

-- rd_transactions
DROP POLICY IF EXISTS "Agents read own rd transactions" ON public.rd_transactions;
CREATE POLICY "Agents read own rd transactions"
  ON public.rd_transactions FOR SELECT TO authenticated
  USING (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()));

DROP POLICY IF EXISTS "Agents insert own rd transactions" ON public.rd_transactions;
CREATE POLICY "Agents insert own rd transactions"
  ON public.rd_transactions FOR INSERT TO authenticated
  WITH CHECK (
    (agent_id = (SELECT auth.uid()) AND public.owns_account(rd_id))
    OR (
      (SELECT public.is_admin())
      AND EXISTS (
        SELECT 1 FROM public.account_identities ai
        WHERE ai.id = rd_transactions.rd_id
          AND ai.agent_id = rd_transactions.agent_id
      )
    )
  );

DROP POLICY IF EXISTS "Agents update own rd transactions" ON public.rd_transactions;
CREATE POLICY "Agents update own rd transactions"
  ON public.rd_transactions FOR UPDATE TO authenticated
  USING (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()))
  WITH CHECK (
    (agent_id = (SELECT auth.uid()) AND public.owns_account(rd_id))
    OR (
      (SELECT public.is_admin())
      AND EXISTS (
        SELECT 1 FROM public.account_identities ai
        WHERE ai.id = rd_transactions.rd_id
          AND ai.agent_id = rd_transactions.agent_id
      )
    )
  );

DROP POLICY IF EXISTS "Agents delete own rd transactions" ON public.rd_transactions;
CREATE POLICY "Agents delete own rd transactions"
  ON public.rd_transactions FOR DELETE TO authenticated
  USING (agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()));

-- recurring_deposits
DROP POLICY IF EXISTS "Agents can manage own recurring deposits" ON public.recurring_deposits;
CREATE POLICY "Agents can manage own recurring deposits"
  ON public.recurring_deposits FOR ALL TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.account_identities
      WHERE account_identities.id = recurring_deposits.id
        AND (account_identities.agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()))
    )
  );

-- savings_accounts
DROP POLICY IF EXISTS "Agents can manage own savings accounts" ON public.savings_accounts;
CREATE POLICY "Agents can manage own savings accounts"
  ON public.savings_accounts FOR ALL TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.account_identities
      WHERE account_identities.id = savings_accounts.id
        AND (account_identities.agent_id = (SELECT auth.uid()) OR (SELECT public.is_admin()))
    )
  );

-- user_roles
DROP POLICY IF EXISTS "Users can see own roles" ON public.user_roles;
CREATE POLICY "Users can see own roles"
  ON public.user_roles FOR SELECT TO authenticated
  USING (user_id = (SELECT auth.uid()) OR (SELECT public.is_admin()));
