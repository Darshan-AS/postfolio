-- ==========================================================================================
-- Scheme Extensions: RD +5Y & TD +Tenure (Phase 2)
-- ==========================================================================================
-- Adds `public.deposit_extensions`, exposes ordered extension arrays on the
-- `security_invoker = true` deposit detail views, extends `admin_audit_logs_action_check`,
-- and adds `save_deposit_extension` / `delete_deposit_extension` write RPC envelopes.
--
-- Design invariants:
--   * Dart owns business rules & enum vocabularies; Postgres mirrors enum tokens in CHECKs
--     via explicit `ADD CONSTRAINT` statements so `sql_enum_contract_test.dart` tracks them.
--   * Admin acting-as (`p_agent_id`) and audit logging (`public.admin_audit_logs`) preserved.
--   * Parent deposit & `account_identities.updated_at` are bumped on extension mutations so
--     agent-filtered Realtime listeners refresh detail views automatically.
-- ==========================================================================================

-- ------------------------------------------------------------------------------------------
-- 1. `public.deposit_extensions` Table, Constraints, Indexes & RLS
-- ------------------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.deposit_extensions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  agent_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  account_id UUID NOT NULL REFERENCES public.account_identities(id) ON DELETE CASCADE,
  extension_no INT NOT NULL CHECK (extension_no >= 1),
  extended_from_date DATE NOT NULL,
  added_years INT NOT NULL CHECK (added_years >= 0),
  added_months INT NOT NULL DEFAULT 0 CHECK (added_months >= 0),
  interest_rate NUMERIC(5,2) NOT NULL CHECK (interest_rate > 0),
  rd_mode TEXT,
  notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (account_id, extension_no),
  CHECK (added_years > 0 OR added_months > 0)
);

ALTER TABLE public.deposit_extensions
  DROP CONSTRAINT IF EXISTS deposit_extensions_rd_mode_check;

ALTER TABLE public.deposit_extensions
  ADD CONSTRAINT deposit_extensions_rd_mode_check
    CHECK (rd_mode IN ('withDeposits', 'withoutDeposits'));

CREATE INDEX IF NOT EXISTS idx_deposit_extensions_agent_account
  ON public.deposit_extensions (agent_id, account_id, extension_no);

ALTER TABLE public.deposit_extensions ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON public.deposit_extensions FROM PUBLIC, anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.deposit_extensions TO authenticated, service_role;

DROP POLICY IF EXISTS "Agents read own deposit extensions" ON public.deposit_extensions;
CREATE POLICY "Agents read own deposit extensions" ON public.deposit_extensions
  FOR SELECT USING (agent_id = auth.uid() OR public.is_admin());

DROP POLICY IF EXISTS "Agents insert own deposit extensions" ON public.deposit_extensions;
CREATE POLICY "Agents insert own deposit extensions" ON public.deposit_extensions
  FOR INSERT WITH CHECK (
    (agent_id = auth.uid() AND public.owns_account(account_id))
    OR (
      public.is_admin() AND EXISTS (
        SELECT 1 FROM public.account_identities ai
        WHERE ai.id = account_id AND ai.agent_id = deposit_extensions.agent_id
      )
    )
  );

DROP POLICY IF EXISTS "Agents update own deposit extensions" ON public.deposit_extensions;
CREATE POLICY "Agents update own deposit extensions" ON public.deposit_extensions
  FOR UPDATE
  USING (agent_id = auth.uid() OR public.is_admin())
  WITH CHECK (
    (agent_id = auth.uid() AND public.owns_account(account_id))
    OR (
      public.is_admin() AND EXISTS (
        SELECT 1 FROM public.account_identities ai
        WHERE ai.id = account_id AND ai.agent_id = deposit_extensions.agent_id
      )
    )
  );

DROP POLICY IF EXISTS "Agents delete own deposit extensions" ON public.deposit_extensions;
CREATE POLICY "Agents delete own deposit extensions" ON public.deposit_extensions
  FOR DELETE USING (agent_id = auth.uid() OR public.is_admin());

-- ------------------------------------------------------------------------------------------
-- 2. Extend `public.admin_audit_logs` Action CHECK Constraint
-- ------------------------------------------------------------------------------------------
ALTER TABLE public.admin_audit_logs
  DROP CONSTRAINT IF EXISTS admin_audit_logs_action_check;

ALTER TABLE public.admin_audit_logs
  ADD CONSTRAINT admin_audit_logs_action_check CHECK (
    action IN (
      'start',
      'end',
      'rpc:save_customer_with_sb_account',
      'rpc:save_one_time_deposit',
      'rpc:save_recurring_deposit',
      'rpc:set_deposit_status',
      'rpc:delete_customer',
      'rpc:apply_rd_ledger_change',
      'rpc:save_deposit_extension',
      'rpc:delete_deposit_extension'
    )
  );

-- ------------------------------------------------------------------------------------------
-- 3. Update `security_invoker = true` Deposit Detail Views with `extensions`
-- ------------------------------------------------------------------------------------------
CREATE OR REPLACE VIEW public.one_time_deposit_details_view WITH (security_invoker = true) AS
SELECT
  d.id,
  ai.agent_id,
  ai.customer_id,
  c.name AS customer_name,
  d.status,
  d.scheme_type,
  d.account_no,
  d.principal_amount,
  d.interest_rate,
  d.term_years,
  d.term_months,
  d.start_date,
  d.created_at,
  d.updated_at,
  COALESCE(
    (
      SELECT jsonb_agg(
        jsonb_build_object(
          'name', n.name,
          'relationship', n.relationship,
          'custom_relationship', n.custom_relationship,
          'percentage', n.percentage
        )
      )
      FROM public.nominees n
      WHERE n.account_id = d.id
    ),
    '[]'::jsonb
  ) AS nominees,
  d.closed_at,
  d.closure_reason,
  d.closure_notes,
  COALESCE(
    (
      SELECT jsonb_agg(
        jsonb_build_object(
          'id', e.id,
          'extension_no', e.extension_no,
          'extended_from_date', e.extended_from_date,
          'added_years', e.added_years,
          'added_months', e.added_months,
          'interest_rate', e.interest_rate,
          'rd_mode', e.rd_mode,
          'notes', e.notes,
          'created_at', e.created_at
        )
        ORDER BY e.extension_no ASC
      )
      FROM public.deposit_extensions e
      WHERE e.account_id = d.id
    ),
    '[]'::jsonb
  ) AS extensions
FROM public.one_time_deposits d
JOIN public.account_identities ai ON ai.id = d.id AND ai.account_type = 'OTD'
JOIN public.customers c ON c.id = ai.customer_id;

CREATE OR REPLACE VIEW public.recurring_deposit_details_view WITH (security_invoker = true) AS
SELECT
  d.id,
  ai.agent_id,
  ai.customer_id,
  c.name AS customer_name,
  d.status,
  d.scheme_type,
  d.account_no,
  d.serial_no,
  d.installment_amount,
  d.interest_rate,
  d.term_years,
  d.term_months,
  d.start_date,
  d.initial_paid_installments,
  d.opening_receivable,
  d.created_at,
  d.updated_at,
  COALESCE(
    (
      SELECT jsonb_agg(
        jsonb_build_object(
          'name', n.name,
          'relationship', n.relationship,
          'custom_relationship', n.custom_relationship,
          'percentage', n.percentage
        )
      )
      FROM public.nominees n
      WHERE n.account_id = d.id
    ),
    '[]'::jsonb
  ) AS nominees,
  d.discontinued_at,
  d.closed_at,
  d.closure_reason,
  d.closure_notes,
  COALESCE(
    (
      SELECT jsonb_agg(
        jsonb_build_object(
          'id', e.id,
          'extension_no', e.extension_no,
          'extended_from_date', e.extended_from_date,
          'added_years', e.added_years,
          'added_months', e.added_months,
          'interest_rate', e.interest_rate,
          'rd_mode', e.rd_mode,
          'notes', e.notes,
          'created_at', e.created_at
        )
        ORDER BY e.extension_no ASC
      )
      FROM public.deposit_extensions e
      WHERE e.account_id = d.id
    ),
    '[]'::jsonb
  ) AS extensions
FROM public.recurring_deposits d
JOIN public.account_identities ai ON ai.id = d.id AND ai.account_type = 'RD'
JOIN public.customers c ON c.id = ai.customer_id;

-- ------------------------------------------------------------------------------------------
-- 4. Extension Write RPC Envelopes
-- ------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.save_deposit_extension(
  p_id UUID,
  p_account_id UUID,
  p_extension_no INT,
  p_extended_from_date DATE,
  p_added_years INT,
  p_added_months INT DEFAULT 0,
  p_interest_rate NUMERIC DEFAULT NULL,
  p_rd_mode TEXT DEFAULT NULL,
  p_notes TEXT DEFAULT NULL,
  p_agent_id UUID DEFAULT NULL
) RETURNS VOID AS $$
DECLARE
  v_agent_id UUID := private.resolve_acting_agent(p_agent_id, 'write');
  v_account_type TEXT;
  v_extension_id UUID := COALESCE(p_id, gen_random_uuid());
BEGIN
  SELECT account_type INTO v_account_type
  FROM public.account_identities
  WHERE id = p_account_id AND agent_id = v_agent_id;

  IF NOT FOUND THEN
    PERFORM private.assert_account_owner(p_account_id, v_agent_id);
    RAISE EXCEPTION 'Deposit not found'
      USING ERRCODE = 'no_data_found';
  END IF;

  IF v_account_type NOT IN ('RD', 'OTD') THEN
    RAISE EXCEPTION 'Account % is not a deposit (type: %)', p_account_id, v_account_type
      USING ERRCODE = 'check_violation';
  END IF;

  IF p_id IS NOT NULL AND EXISTS (
    SELECT 1 FROM public.deposit_extensions
    WHERE id = p_id AND (agent_id <> v_agent_id OR account_id <> p_account_id)
  ) THEN
    RAISE EXCEPTION 'Unauthorized: Extension does not belong to active agent or account'
      USING ERRCODE = 'insufficient_privilege';
  END IF;

  INSERT INTO public.deposit_extensions (
    id, agent_id, account_id, extension_no, extended_from_date,
    added_years, added_months, interest_rate, rd_mode, notes
  )
  VALUES (
    v_extension_id,
    v_agent_id,
    p_account_id,
    p_extension_no,
    p_extended_from_date,
    p_added_years,
    COALESCE(p_added_months, 0),
    p_interest_rate,
    p_rd_mode,
    p_notes
  )
  ON CONFLICT (id) DO UPDATE SET
    extension_no = EXCLUDED.extension_no,
    extended_from_date = EXCLUDED.extended_from_date,
    added_years = EXCLUDED.added_years,
    added_months = EXCLUDED.added_months,
    interest_rate = EXCLUDED.interest_rate,
    rd_mode = EXCLUDED.rd_mode,
    notes = EXCLUDED.notes;

  IF v_account_type = 'RD' THEN
    UPDATE public.recurring_deposits
    SET updated_at = NOW()
    WHERE id = p_account_id;
  ELSE
    UPDATE public.one_time_deposits
    SET updated_at = NOW()
    WHERE id = p_account_id;
  END IF;

  UPDATE public.account_identities
  SET updated_at = NOW()
  WHERE id = p_account_id AND agent_id = v_agent_id;

  IF v_agent_id <> auth.uid() THEN
    PERFORM public.log_admin_acting_as_event(v_agent_id, 'rpc:save_deposit_extension', v_extension_id);
  END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private;

CREATE OR REPLACE FUNCTION public.delete_deposit_extension(
  p_id UUID,
  p_agent_id UUID DEFAULT NULL
) RETURNS VOID AS $$
DECLARE
  v_agent_id UUID := private.resolve_acting_agent(p_agent_id, 'write');
  v_account_id UUID;
  v_account_type TEXT;
BEGIN
  SELECT e.account_id, ai.account_type
  INTO v_account_id, v_account_type
  FROM public.deposit_extensions e
  JOIN public.account_identities ai ON ai.id = e.account_id
  WHERE e.id = p_id AND e.agent_id = v_agent_id AND ai.agent_id = v_agent_id;

  IF NOT FOUND THEN
    SELECT e.account_id INTO v_account_id
    FROM public.deposit_extensions e
    WHERE e.id = p_id;

    IF FOUND THEN
      PERFORM private.assert_account_owner(v_account_id, v_agent_id);
    END IF;

    RAISE EXCEPTION 'Deposit extension not found'
      USING ERRCODE = 'no_data_found';
  END IF;

  DELETE FROM public.deposit_extensions
  WHERE id = p_id AND agent_id = v_agent_id;

  IF v_account_type = 'RD' THEN
    UPDATE public.recurring_deposits
    SET updated_at = NOW()
    WHERE id = v_account_id;
  ELSIF v_account_type = 'OTD' THEN
    UPDATE public.one_time_deposits
    SET updated_at = NOW()
    WHERE id = v_account_id;
  END IF;

  UPDATE public.account_identities
  SET updated_at = NOW()
  WHERE id = v_account_id AND agent_id = v_agent_id;

  IF v_agent_id <> auth.uid() THEN
    PERFORM public.log_admin_acting_as_event(v_agent_id, 'rpc:delete_deposit_extension', p_id);
  END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private;

-- ------------------------------------------------------------------------------------------
-- 5. Least-Privilege Grants for Extension RPCs
-- ------------------------------------------------------------------------------------------
REVOKE ALL ON FUNCTION public.save_deposit_extension(
  UUID, UUID, INT, DATE, INT, INT, NUMERIC, TEXT, TEXT, UUID
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.save_deposit_extension(
  UUID, UUID, INT, DATE, INT, INT, NUMERIC, TEXT, TEXT, UUID
) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.delete_deposit_extension(
  UUID, UUID
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.delete_deposit_extension(
  UUID, UUID
) TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';
