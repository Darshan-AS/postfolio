-- ==========================================================================================
-- Deposit Account Notes (RD & OTD)
-- ==========================================================================================
-- Adds a nullable one-line disambiguation `notes` column to `recurring_deposits` and
-- `one_time_deposits`, exposes it on both `security_invoker = true` detail views, and
-- extends `save_recurring_deposit` and `save_one_time_deposit` with a backward-compatible
-- `p_notes TEXT DEFAULT NULL` parameter.
--
-- Design invariants:
--   * `notes` is purely descriptive metadata: never locked by ledger-fact or extension
--     integrity triggers, and never invalidates `rd_ledger_summary`.
--   * No ambiguous RPC overloads: drop prior signatures before recreating them in the same
--     migration transaction, then re-apply least-privilege GRANTs.
-- ==========================================================================================

-- ------------------------------------------------------------------------------------------
-- 1. Schema Columns
-- ------------------------------------------------------------------------------------------
ALTER TABLE public.recurring_deposits
  ADD COLUMN IF NOT EXISTS notes TEXT;

ALTER TABLE public.one_time_deposits
  ADD COLUMN IF NOT EXISTS notes TEXT;

-- ------------------------------------------------------------------------------------------
-- 2. Update `security_invoker = true` Deposit Detail Views (append `notes` at end)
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
  ) AS extensions,
  d.notes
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
  ) AS extensions,
  d.notes
FROM public.recurring_deposits d
JOIN public.account_identities ai ON ai.id = d.id AND ai.account_type = 'RD'
JOIN public.customers c ON c.id = ai.customer_id;

-- ------------------------------------------------------------------------------------------
-- 3. Update Deposit Write RPC Envelopes
-- ------------------------------------------------------------------------------------------
DROP FUNCTION IF EXISTS public.save_one_time_deposit(
  UUID, UUID, TEXT, TEXT, TEXT, NUMERIC, NUMERIC, INTEGER, INTEGER, DATE, JSONB, UUID, DATE, TEXT, TEXT
);

CREATE OR REPLACE FUNCTION public.save_one_time_deposit(
  p_id UUID,
  p_customer_id UUID,
  p_status TEXT,
  p_scheme_type TEXT,
  p_account_no TEXT DEFAULT NULL,
  p_principal_amount NUMERIC DEFAULT 0,
  p_interest_rate NUMERIC DEFAULT 0,
  p_term_years INTEGER DEFAULT 0,
  p_term_months INTEGER DEFAULT 0,
  p_start_date DATE DEFAULT CURRENT_DATE,
  p_nominees JSONB DEFAULT '[]'::jsonb,
  p_agent_id UUID DEFAULT NULL,
  p_closed_at DATE DEFAULT NULL,
  p_closure_reason TEXT DEFAULT NULL,
  p_closure_notes TEXT DEFAULT NULL,
  p_notes TEXT DEFAULT NULL
) RETURNS UUID AS $$
DECLARE
  v_agent_id UUID := private.resolve_acting_agent(p_agent_id, 'write');
  v_notes TEXT := NULLIF(TRIM(p_notes), '');
BEGIN
  PERFORM private.assert_customer_owner(p_customer_id, v_agent_id);
  PERFORM private.assert_account_owner(p_id, v_agent_id);

  PERFORM private.upsert_account_identity(p_id, p_customer_id, v_agent_id, 'OTD');

  INSERT INTO public.one_time_deposits (
    id, status, scheme_type, account_no,
    principal_amount, interest_rate, term_years, term_months, start_date,
    closed_at, closure_reason, closure_notes, notes
  )
  VALUES (
    p_id, p_status, p_scheme_type, p_account_no,
    p_principal_amount, p_interest_rate, p_term_years, p_term_months, p_start_date,
    p_closed_at, p_closure_reason, p_closure_notes, v_notes
  )
  ON CONFLICT (id) DO UPDATE SET
    status = EXCLUDED.status,
    scheme_type = EXCLUDED.scheme_type,
    account_no = EXCLUDED.account_no,
    principal_amount = EXCLUDED.principal_amount,
    interest_rate = EXCLUDED.interest_rate,
    term_years = EXCLUDED.term_years,
    term_months = EXCLUDED.term_months,
    start_date = EXCLUDED.start_date,
    closed_at = EXCLUDED.closed_at,
    closure_reason = EXCLUDED.closure_reason,
    closure_notes = EXCLUDED.closure_notes,
    notes = EXCLUDED.notes,
    updated_at = NOW();

  PERFORM private.replace_account_nominees(p_id, p_nominees);

  IF v_agent_id <> auth.uid() THEN
    PERFORM public.log_admin_acting_as_event(v_agent_id, 'rpc:save_one_time_deposit', p_id);
  END IF;

  RETURN p_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private;

DROP FUNCTION IF EXISTS public.save_recurring_deposit(
  UUID, UUID, TEXT, TEXT, TEXT, TEXT, NUMERIC, NUMERIC, INTEGER, INTEGER, DATE, JSONB, INTEGER, NUMERIC, UUID, DATE, DATE, TEXT, TEXT
);

CREATE OR REPLACE FUNCTION public.save_recurring_deposit(
  p_id UUID,
  p_customer_id UUID,
  p_status TEXT,
  p_scheme_type TEXT,
  p_account_no TEXT DEFAULT NULL,
  p_serial_no TEXT DEFAULT NULL,
  p_installment_amount NUMERIC DEFAULT 0,
  p_interest_rate NUMERIC DEFAULT 0,
  p_term_years INTEGER DEFAULT 0,
  p_term_months INTEGER DEFAULT 0,
  p_start_date DATE DEFAULT CURRENT_DATE,
  p_nominees JSONB DEFAULT '[]'::jsonb,
  p_initial_paid_installments INTEGER DEFAULT 0,
  p_opening_receivable NUMERIC DEFAULT 0,
  p_agent_id UUID DEFAULT NULL,
  p_discontinued_at DATE DEFAULT NULL,
  p_closed_at DATE DEFAULT NULL,
  p_closure_reason TEXT DEFAULT NULL,
  p_closure_notes TEXT DEFAULT NULL,
  p_notes TEXT DEFAULT NULL
) RETURNS UUID AS $$
DECLARE
  v_agent_id UUID := private.resolve_acting_agent(p_agent_id, 'write');
  v_notes TEXT := NULLIF(TRIM(p_notes), '');
BEGIN
  PERFORM private.assert_customer_owner(p_customer_id, v_agent_id);
  PERFORM private.assert_account_owner(p_id, v_agent_id);

  PERFORM private.upsert_account_identity(p_id, p_customer_id, v_agent_id, 'RD');

  INSERT INTO public.recurring_deposits (
    id, status, scheme_type, account_no, serial_no,
    installment_amount, interest_rate, term_years, term_months, start_date,
    initial_paid_installments, opening_receivable,
    discontinued_at, closed_at, closure_reason, closure_notes, notes
  )
  VALUES (
    p_id, p_status, p_scheme_type, p_account_no, p_serial_no,
    p_installment_amount, p_interest_rate, p_term_years, p_term_months, p_start_date,
    p_initial_paid_installments, p_opening_receivable,
    p_discontinued_at, p_closed_at, p_closure_reason, p_closure_notes, v_notes
  )
  ON CONFLICT (id) DO UPDATE SET
    status = EXCLUDED.status,
    scheme_type = EXCLUDED.scheme_type,
    account_no = EXCLUDED.account_no,
    serial_no = EXCLUDED.serial_no,
    installment_amount = EXCLUDED.installment_amount,
    interest_rate = EXCLUDED.interest_rate,
    term_years = EXCLUDED.term_years,
    term_months = EXCLUDED.term_months,
    start_date = EXCLUDED.start_date,
    initial_paid_installments = EXCLUDED.initial_paid_installments,
    opening_receivable = EXCLUDED.opening_receivable,
    discontinued_at = EXCLUDED.discontinued_at,
    closed_at = EXCLUDED.closed_at,
    closure_reason = EXCLUDED.closure_reason,
    closure_notes = EXCLUDED.closure_notes,
    notes = EXCLUDED.notes,
    updated_at = NOW();

  PERFORM private.replace_account_nominees(p_id, p_nominees);

  IF v_agent_id <> auth.uid() THEN
    PERFORM public.log_admin_acting_as_event(v_agent_id, 'rpc:save_recurring_deposit', p_id);
  END IF;

  RETURN p_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private;

-- ------------------------------------------------------------------------------------------
-- 4. Least-Privilege Grants
-- ------------------------------------------------------------------------------------------
REVOKE ALL ON FUNCTION public.save_one_time_deposit(
  UUID, UUID, TEXT, TEXT, TEXT, NUMERIC, NUMERIC, INTEGER, INTEGER, DATE, JSONB, UUID, DATE, TEXT, TEXT, TEXT
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.save_one_time_deposit(
  UUID, UUID, TEXT, TEXT, TEXT, NUMERIC, NUMERIC, INTEGER, INTEGER, DATE, JSONB, UUID, DATE, TEXT, TEXT, TEXT
) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.save_recurring_deposit(
  UUID, UUID, TEXT, TEXT, TEXT, TEXT, NUMERIC, NUMERIC, INTEGER, INTEGER, DATE, JSONB, INTEGER, NUMERIC, UUID, DATE, DATE, TEXT, TEXT, TEXT
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.save_recurring_deposit(
  UUID, UUID, TEXT, TEXT, TEXT, TEXT, NUMERIC, NUMERIC, INTEGER, INTEGER, DATE, JSONB, INTEGER, NUMERIC, UUID, DATE, DATE, TEXT, TEXT, TEXT
) TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';
