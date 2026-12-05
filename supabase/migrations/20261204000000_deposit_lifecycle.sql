-- ==========================================================================================
-- Deposit Lifecycle & Safe Closure (Phase 1)
-- ==========================================================================================
-- Adds discontinued RD status and lifecycle/closure audit columns on `recurring_deposits`
-- and `one_time_deposits`, exposes them on the `security_invoker = true` detail views,
-- and extends `set_deposit_status`, `save_recurring_deposit`, and `save_one_time_deposit`
-- with backward-compatible defaulted parameters.
--
-- Design invariants:
--   * Dart owns business rules & enum vocabularies; Postgres mirrors enum tokens in CHECKs.
--   * No ambiguous overloads: drop previous RPC signatures before creating the new ones
--     in the same migration transaction, then re-apply least-privilege GRANTs.
--   * Admin acting-as (`p_agent_id`) and audit logging (`public.admin_audit_logs`) preserved.
-- ==========================================================================================

-- ------------------------------------------------------------------------------------------
-- 1. Schema Columns & Enum CHECK Constraints
-- ------------------------------------------------------------------------------------------
ALTER TABLE public.recurring_deposits
  ADD COLUMN IF NOT EXISTS discontinued_at DATE,
  ADD COLUMN IF NOT EXISTS closed_at DATE,
  ADD COLUMN IF NOT EXISTS closure_reason TEXT,
  ADD COLUMN IF NOT EXISTS closure_notes TEXT;

ALTER TABLE public.recurring_deposits
  DROP CONSTRAINT IF EXISTS recurring_deposits_status_check,
  DROP CONSTRAINT IF EXISTS recurring_deposits_closure_reason_check;

ALTER TABLE public.recurring_deposits
  ADD CONSTRAINT recurring_deposits_status_check
    CHECK (status IN ('active', 'discontinued', 'closed')),
  ADD CONSTRAINT recurring_deposits_closure_reason_check
    CHECK (closure_reason IN ('matured', 'premature', 'handedOff'));

ALTER TABLE public.one_time_deposits
  ADD COLUMN IF NOT EXISTS closed_at DATE,
  ADD COLUMN IF NOT EXISTS closure_reason TEXT,
  ADD COLUMN IF NOT EXISTS closure_notes TEXT;

ALTER TABLE public.one_time_deposits
  DROP CONSTRAINT IF EXISTS one_time_deposits_closure_reason_check;

ALTER TABLE public.one_time_deposits
  ADD CONSTRAINT one_time_deposits_closure_reason_check
    CHECK (closure_reason IN ('matured', 'premature', 'handedOff'));

-- ------------------------------------------------------------------------------------------
-- 2. Update `security_invoker = true` Deposit Detail Views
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
  d.closure_notes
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
  d.closure_notes
FROM public.recurring_deposits d
JOIN public.account_identities ai ON ai.id = d.id AND ai.account_type = 'RD'
JOIN public.customers c ON c.id = ai.customer_id;

-- ------------------------------------------------------------------------------------------
-- 3. Update Deposit Write RPC Envelopes (drop previous overloads, add defaulted params)
-- ------------------------------------------------------------------------------------------

-- 3a. set_deposit_status
DROP FUNCTION IF EXISTS public.set_deposit_status(UUID, TEXT, UUID);

CREATE OR REPLACE FUNCTION public.set_deposit_status(
  p_id UUID,
  p_status TEXT,
  p_agent_id UUID DEFAULT NULL,
  p_discontinued_at DATE DEFAULT NULL,
  p_closed_at DATE DEFAULT NULL,
  p_closure_reason TEXT DEFAULT NULL,
  p_closure_notes TEXT DEFAULT NULL
) RETURNS VOID AS $$
DECLARE
  v_agent_id UUID := private.resolve_acting_agent(p_agent_id, 'write');
  v_account_type TEXT;
  v_status TEXT := TRIM(COALESCE(p_status, ''));
BEGIN
  IF v_status = '' THEN
    RAISE EXCEPTION 'Deposit status cannot be empty'
      USING ERRCODE = 'check_violation';
  END IF;

  SELECT account_type INTO v_account_type
  FROM public.account_identities
  WHERE id = p_id AND agent_id = v_agent_id;

  IF NOT FOUND THEN
    PERFORM private.assert_account_owner(p_id, v_agent_id);
    RAISE EXCEPTION 'Deposit not found'
      USING ERRCODE = 'no_data_found';
  END IF;

  IF v_account_type = 'OTD' THEN
    IF v_status = 'closed' THEN
      UPDATE public.one_time_deposits
      SET status = v_status,
          closed_at = p_closed_at,
          closure_reason = p_closure_reason,
          closure_notes = p_closure_notes,
          updated_at = NOW()
      WHERE id = p_id;
    ELSE
      UPDATE public.one_time_deposits
      SET status = v_status,
          closed_at = NULL,
          closure_reason = NULL,
          closure_notes = NULL,
          updated_at = NOW()
      WHERE id = p_id;
    END IF;
  ELSIF v_account_type = 'RD' THEN
    IF v_status = 'closed' THEN
      UPDATE public.recurring_deposits
      SET status = v_status,
          discontinued_at = COALESCE(p_discontinued_at, discontinued_at),
          closed_at = p_closed_at,
          closure_reason = p_closure_reason,
          closure_notes = p_closure_notes,
          updated_at = NOW()
      WHERE id = p_id;
    ELSIF v_status = 'discontinued' THEN
      UPDATE public.recurring_deposits
      SET status = v_status,
          discontinued_at = p_discontinued_at,
          closed_at = NULL,
          closure_reason = NULL,
          closure_notes = NULL,
          updated_at = NOW()
      WHERE id = p_id;
    ELSIF v_status = 'active' THEN
      UPDATE public.recurring_deposits
      SET status = v_status,
          discontinued_at = NULL,
          closed_at = NULL,
          closure_reason = NULL,
          closure_notes = NULL,
          updated_at = NOW()
      WHERE id = p_id;
    ELSE
      UPDATE public.recurring_deposits
      SET status = v_status,
          updated_at = NOW()
      WHERE id = p_id;
    END IF;
  ELSE
    RAISE EXCEPTION 'Account % is not a deposit (type: %)', p_id, v_account_type
      USING ERRCODE = 'check_violation';
  END IF;

  UPDATE public.account_identities
  SET updated_at = NOW()
  WHERE id = p_id AND agent_id = v_agent_id;

  IF v_agent_id <> auth.uid() THEN
    PERFORM public.log_admin_acting_as_event(v_agent_id, 'rpc:set_deposit_status', p_id);
  END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private;

-- 3b. save_one_time_deposit
DROP FUNCTION IF EXISTS public.save_one_time_deposit(
  UUID, UUID, TEXT, TEXT, TEXT, NUMERIC, NUMERIC, INTEGER, INTEGER, DATE, JSONB, UUID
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
  p_closure_notes TEXT DEFAULT NULL
) RETURNS UUID AS $$
DECLARE
  v_agent_id UUID := private.resolve_acting_agent(p_agent_id, 'write');
BEGIN
  PERFORM private.assert_customer_owner(p_customer_id, v_agent_id);
  PERFORM private.assert_account_owner(p_id, v_agent_id);

  PERFORM private.upsert_account_identity(p_id, p_customer_id, v_agent_id, 'OTD');

  INSERT INTO public.one_time_deposits (
    id, status, scheme_type, account_no,
    principal_amount, interest_rate, term_years, term_months, start_date,
    closed_at, closure_reason, closure_notes
  )
  VALUES (
    p_id, p_status, p_scheme_type, p_account_no,
    p_principal_amount, p_interest_rate, p_term_years, p_term_months, p_start_date,
    p_closed_at, p_closure_reason, p_closure_notes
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
    updated_at = NOW();

  PERFORM private.replace_account_nominees(p_id, p_nominees);

  IF v_agent_id <> auth.uid() THEN
    PERFORM public.log_admin_acting_as_event(v_agent_id, 'rpc:save_one_time_deposit', p_id);
  END IF;

  RETURN p_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private;

-- 3c. save_recurring_deposit
DROP FUNCTION IF EXISTS public.save_recurring_deposit(
  UUID, UUID, TEXT, TEXT, TEXT, TEXT, NUMERIC, NUMERIC, INTEGER, INTEGER, DATE, JSONB, INTEGER, NUMERIC, UUID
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
  p_closure_notes TEXT DEFAULT NULL
) RETURNS UUID AS $$
DECLARE
  v_agent_id UUID := private.resolve_acting_agent(p_agent_id, 'write');
BEGIN
  PERFORM private.assert_customer_owner(p_customer_id, v_agent_id);
  PERFORM private.assert_account_owner(p_id, v_agent_id);

  PERFORM private.upsert_account_identity(p_id, p_customer_id, v_agent_id, 'RD');

  INSERT INTO public.recurring_deposits (
    id, status, scheme_type, account_no, serial_no,
    installment_amount, interest_rate, term_years, term_months, start_date,
    initial_paid_installments, opening_receivable,
    discontinued_at, closed_at, closure_reason, closure_notes
  )
  VALUES (
    p_id, p_status, p_scheme_type, p_account_no, p_serial_no,
    p_installment_amount, p_interest_rate, p_term_years, p_term_months, p_start_date,
    p_initial_paid_installments, p_opening_receivable,
    p_discontinued_at, p_closed_at, p_closure_reason, p_closure_notes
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
    updated_at = NOW();

  PERFORM private.replace_account_nominees(p_id, p_nominees);

  IF v_agent_id <> auth.uid() THEN
    PERFORM public.log_admin_acting_as_event(v_agent_id, 'rpc:save_recurring_deposit', p_id);
  END IF;

  RETURN p_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private;

-- ------------------------------------------------------------------------------------------
-- 4. Least-Privilege Grants for Updated Functions
-- ------------------------------------------------------------------------------------------
REVOKE ALL ON FUNCTION public.set_deposit_status(
  UUID, TEXT, UUID, DATE, DATE, TEXT, TEXT
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_deposit_status(
  UUID, TEXT, UUID, DATE, DATE, TEXT, TEXT
) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.save_one_time_deposit(
  UUID, UUID, TEXT, TEXT, TEXT, NUMERIC, NUMERIC, INTEGER, INTEGER, DATE, JSONB, UUID, DATE, TEXT, TEXT
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.save_one_time_deposit(
  UUID, UUID, TEXT, TEXT, TEXT, NUMERIC, NUMERIC, INTEGER, INTEGER, DATE, JSONB, UUID, DATE, TEXT, TEXT
) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.save_recurring_deposit(
  UUID, UUID, TEXT, TEXT, TEXT, TEXT, NUMERIC, NUMERIC, INTEGER, INTEGER, DATE, JSONB, INTEGER, NUMERIC, UUID, DATE, DATE, TEXT, TEXT
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.save_recurring_deposit(
  UUID, UUID, TEXT, TEXT, TEXT, TEXT, NUMERIC, NUMERIC, INTEGER, INTEGER, DATE, JSONB, INTEGER, NUMERIC, UUID, DATE, DATE, TEXT, TEXT
) TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';
