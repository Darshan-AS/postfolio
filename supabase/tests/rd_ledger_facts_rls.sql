-- Self-asserting RLS, privilege, FK-cascade, and RPC contract suite for Postfolio.
-- Every case runs inside BEGIN ... ROLLBACK (zero persistent side effects) and asserts
-- exact outcomes or SQLSTATEs; psql exits non-zero immediately if any positive OR negative
-- invariant regresses.
--
-- Run locally or in CI:
--   docker exec -i supabase_db_postfolio psql -v ON_ERROR_STOP=1 -U postgres -d postgres < supabase/tests/rd_ledger_facts_rls.sql

\set ON_ERROR_STOP on

-- Ensure seed fixture exists before running assertions.
DO $$
BEGIN
  ASSERT EXISTS (
    SELECT 1 FROM public.account_identities WHERE account_type = 'RD'
  ), 'Seed precondition failed: expected at least one seeded RD in public.account_identities';
END $$;

SELECT ai.id AS rd_id, ai.agent_id AS owner
FROM public.account_identities ai
WHERE ai.account_type = 'RD'
LIMIT 1 \gset

\set other 'dddddddd-0000-4000-8000-000000000002'

SELECT
  d.installment_amount,
  d.start_date,
  d.term_years,
  d.term_months,
  d.initial_paid_installments,
  ai.customer_id,
  d.status,
  d.scheme_type
FROM public.recurring_deposits d
JOIN public.account_identities ai ON ai.id = d.id
WHERE d.id = :'rd_id' \gset

\echo '== CASE 1: owner inserts PO deposit, tx, summary (expect OK)'
BEGIN;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'owner', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_rd_id UUID := (SELECT ai.id FROM public.account_identities ai WHERE ai.account_type = 'RD' LIMIT 1);
  v_owner UUID := auth.uid();
  v_before BIGINT;
  v_after BIGINT;
BEGIN
  SELECT count(*) INTO v_before FROM public.rd_po_deposits WHERE rd_id = v_rd_id;
  INSERT INTO public.rd_po_deposits (rd_id, agent_id, deposited_on, installment_count, amount)
    VALUES (v_rd_id, v_owner, '2026-07-20', 2, 10000);
  INSERT INTO public.rd_transactions (rd_id, agent_id, paid_date, amount, payment_mode)
    VALUES (v_rd_id, v_owner, '2026-07-20', 1000, 'cash');
  INSERT INTO public.rd_ledger_summary (rd_id, agent_id, facts_version, projected_on, open_items)
    VALUES (v_rd_id, v_owner, 1, '2026-07-20', '[{"installment_no":7}]')
    ON CONFLICT (rd_id) DO UPDATE SET facts_version = EXCLUDED.facts_version;
  SELECT count(*) INTO v_after FROM public.rd_po_deposits WHERE rd_id = v_rd_id;
  ASSERT v_after = v_before + 1, 'CASE 1 FAILED: owner PO deposit insert did not persist';
END $$;
ROLLBACK;

\echo '== CASE 2: PO event with zero installments (expect check_violation 23514)'
BEGIN;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'owner', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_rd_id UUID := (SELECT ai.id FROM public.account_identities ai WHERE ai.account_type = 'RD' LIMIT 1);
  v_caught BOOLEAN := FALSE;
BEGIN
  BEGIN
    INSERT INTO public.rd_po_deposits (rd_id, agent_id, deposited_on, installment_count, amount)
      VALUES (v_rd_id, auth.uid(), '2026-07-20', 0, 0);
  EXCEPTION WHEN check_violation THEN
    v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 2 FAILED: expected check_violation on zero-installment PO deposit';
END $$;
ROLLBACK;

\echo '== CASE 3: non-positive payment (expect check_violation 23514)'
BEGIN;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'owner', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_rd_id UUID := (SELECT ai.id FROM public.account_identities ai WHERE ai.account_type = 'RD' LIMIT 1);
  v_caught BOOLEAN := FALSE;
BEGIN
  BEGIN
    INSERT INTO public.rd_transactions (rd_id, agent_id, paid_date, amount, payment_mode)
      VALUES (v_rd_id, auth.uid(), '2026-07-20', 0, 'cash');
  EXCEPTION WHEN check_violation THEN
    v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 3 FAILED: expected check_violation on non-positive payment';
END $$;
ROLLBACK;

\echo '== CASE 4: OTHER agent inserts PO deposit on owner RD with own agent_id (expect RLS 42501)'
BEGIN;
INSERT INTO auth.users (instance_id,id,aud,role,email,raw_user_meta_data,confirmation_token,recovery_token,email_change_token_new,email_change)
VALUES ('00000000-0000-4000-8000-000000000000','dddddddd-0000-4000-8000-000000000002','authenticated','authenticated','other-agent@example.com','{}','','','','')
ON CONFLICT (id) DO NOTHING;
SELECT set_config('test.target_rd', :'rd_id', true) \gset junk
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'other', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_target_rd UUID := current_setting('test.target_rd')::uuid;
  v_caught BOOLEAN := FALSE;
BEGIN
  BEGIN
    INSERT INTO public.rd_po_deposits (rd_id, agent_id, deposited_on, installment_count, amount)
      VALUES (v_target_rd, auth.uid(), '2026-08-20', 1, 5000);
  EXCEPTION WHEN insufficient_privilege THEN
    v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 4 FAILED: expected RLS insufficient_privilege (42501) on cross-agent PO deposit';
END $$;
ROLLBACK;

\echo '== CASE 5: OTHER agent inserts transaction on owner RD (expect RLS 42501)'
BEGIN;
INSERT INTO auth.users (instance_id,id,aud,role,email,raw_user_meta_data,confirmation_token,recovery_token,email_change_token_new,email_change)
VALUES ('00000000-0000-4000-8000-000000000000','dddddddd-0000-4000-8000-000000000002','authenticated','authenticated','other-agent@example.com','{}','','','','')
ON CONFLICT (id) DO NOTHING;
SELECT set_config('test.target_rd', :'rd_id', true) \gset junk
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'other', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_target_rd UUID := current_setting('test.target_rd')::uuid;
  v_caught BOOLEAN := FALSE;
BEGIN
  BEGIN
    INSERT INTO public.rd_transactions (rd_id, agent_id, paid_date, amount, payment_mode)
      VALUES (v_target_rd, auth.uid(), '2026-07-20', 1000, 'cash');
  EXCEPTION WHEN insufficient_privilege THEN
    v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 5 FAILED: expected RLS insufficient_privilege (42501) on cross-agent transaction';
END $$;
ROLLBACK;

\echo '== CASE 6: save_recurring_deposit is a pure persistence envelope & undo_rd_po_deposit_batch is dropped'
BEGIN;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'owner', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_rec RECORD;
  v_saved UUID;
  v_rpc_exists BOOLEAN;
BEGIN
  SELECT EXISTS (
    SELECT 1 FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public' AND p.proname = 'undo_rd_po_deposit_batch'
  ) INTO v_rpc_exists;
  ASSERT NOT v_rpc_exists, 'CASE 6a FAILED: undo_rd_po_deposit_batch RPC should not exist in SQL';

  SELECT d.*, ai.customer_id INTO v_rec
  FROM public.recurring_deposits d
  JOIN public.account_identities ai ON ai.id = d.id
  LIMIT 1;

  INSERT INTO public.rd_transactions (rd_id, agent_id, paid_date, amount, payment_mode)
    VALUES (v_rec.id, auth.uid(), '2026-07-20', 1000, 'cash');

  -- Structural integrity trigger on recurring_deposits rejects financial-term edits once facts exist.
  BEGIN
    v_saved := public.save_recurring_deposit(
      v_rec.id, v_rec.customer_id, v_rec.status, v_rec.scheme_type,
      NULL, NULL, v_rec.installment_amount + 100, v_rec.interest_rate,
      v_rec.term_years, v_rec.term_months, v_rec.start_date, '[]'::jsonb,
      v_rec.initial_paid_installments, v_rec.opening_receivable
    );
    RAISE EXCEPTION 'CASE 6b FAILED: expected financial-term edit on locked RD to be rejected';
  EXCEPTION WHEN check_violation THEN
    NULL;
  END;
END $$;
ROLLBACK;

\echo '== CASE 7: save_recurring_deposit same terms while locked (expect OK)'
BEGIN;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'owner', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_rec RECORD;
  v_saved UUID;
BEGIN
  SELECT d.*, ai.customer_id INTO v_rec
  FROM public.recurring_deposits d
  JOIN public.account_identities ai ON ai.id = d.id
  LIMIT 1;

  INSERT INTO public.rd_transactions (rd_id, agent_id, paid_date, amount, payment_mode)
    VALUES (v_rec.id, auth.uid(), '2026-07-20', 1000, 'cash');

  v_saved := public.save_recurring_deposit(
    v_rec.id, v_rec.customer_id, v_rec.status, v_rec.scheme_type,
    '999000111', '77', v_rec.installment_amount, v_rec.interest_rate,
    v_rec.term_years, v_rec.term_months, v_rec.start_date, '[]'::jsonb,
    v_rec.initial_paid_installments, v_rec.opening_receivable
  );
  ASSERT v_saved = v_rec.id, 'CASE 7 FAILED: expected metadata edit on locked RD to succeed';
END $$;
ROLLBACK;

\echo '== CASE 8: anon SELECT on public.customers (expect insufficient_privilege 42501)'
BEGIN;
SET LOCAL ROLE anon;
DO $$
DECLARE
  v_cnt BIGINT;
  v_caught BOOLEAN := FALSE;
BEGIN
  BEGIN
    SELECT count(*) INTO v_cnt FROM public.customers;
  EXCEPTION WHEN insufficient_privilege THEN
    v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 8 FAILED: expected anon SELECT on public.customers to be denied';
END $$;
ROLLBACK;

\echo '== CASE 9: authenticated calling private.replace_account_nominees (expect insufficient_privilege 42501)'
BEGIN;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'owner', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_caught BOOLEAN := FALSE;
BEGIN
  BEGIN
    EXECUTE 'SELECT private.replace_account_nominees($1, $2)'
      USING gen_random_uuid(), '[]'::jsonb;
  EXCEPTION WHEN insufficient_privilege THEN
    v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 9 FAILED: expected authenticated access to schema private to be denied';
END $$;
ROLLBACK;

\echo '== CASE 10: set_deposit_status preserves nominees, opening_receivable, and fact-bearing rd_ledger_summary (expect OK)'
BEGIN;
INSERT INTO public.rd_ledger_summary (rd_id, agent_id, facts_version, projected_on, open_items)
VALUES (:'rd_id', :'owner', 42, '2026-07-20', '[]'::jsonb)
ON CONFLICT (rd_id) DO UPDATE SET facts_version = 42, is_stale = false;
SELECT set_config('test.case10_rd', :'rd_id', true) \gset junk
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'owner', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_rd_id UUID := current_setting('test.case10_rd')::uuid;
  v_status TEXT;
  v_receivable_before NUMERIC;
  v_receivable_after NUMERIC;
  v_nominees INT;
  v_summary_ver BIGINT;
  v_summary_stale BOOLEAN;
BEGIN
  SELECT opening_receivable INTO v_receivable_before FROM public.recurring_deposits WHERE id = v_rd_id;
  PERFORM public.set_deposit_status(v_rd_id, 'closed');
  SELECT
    d.status,
    d.opening_receivable,
    jsonb_array_length(v.nominees),
    (SELECT s.facts_version FROM public.rd_ledger_summary s WHERE s.rd_id = v_rd_id),
    (SELECT s.is_stale FROM public.rd_ledger_summary s WHERE s.rd_id = v_rd_id)
  INTO v_status, v_receivable_after, v_nominees, v_summary_ver, v_summary_stale
  FROM public.recurring_deposits d
  JOIN public.recurring_deposit_details_view v ON v.id = d.id
  WHERE d.id = v_rd_id;

  ASSERT v_status = 'closed', 'CASE 10 FAILED: status was not updated to closed';
  ASSERT v_receivable_after = v_receivable_before, 'CASE 10 FAILED: opening_receivable was clobbered';
  ASSERT v_nominees >= 1, 'CASE 10 FAILED: nominees were wiped by set_deposit_status';
  ASSERT v_summary_ver = 42, 'CASE 10 FAILED: rd_ledger_summary was deleted by set_deposit_status';
  ASSERT v_summary_stale = TRUE, 'CASE 10 FAILED: fact-bearing rd_ledger_summary was not marked is_stale';
END $$;
ROLLBACK;

\echo '== CASE 11: OTHER agent calling set_deposit_status on owner RD (expect insufficient_privilege 42501)'
BEGIN;
INSERT INTO auth.users (instance_id,id,aud,role,email,raw_user_meta_data,confirmation_token,recovery_token,email_change_token_new,email_change)
VALUES ('00000000-0000-0000-0000-000000000000','dddddddd-0000-4000-8000-000000000002','authenticated','authenticated','other-agent@example.com','{}','','','','')
ON CONFLICT (id) DO NOTHING;
SELECT set_config('test.target_rd', :'rd_id', true) \gset junk
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'other', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_target_rd UUID := current_setting('test.target_rd')::uuid;
  v_caught BOOLEAN := FALSE;
BEGIN
  BEGIN
    PERFORM public.set_deposit_status(v_target_rd, 'closed');
  EXCEPTION WHEN insufficient_privilege THEN
    v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 11 FAILED: expected cross-agent set_deposit_status to fail with insufficient_privilege';
END $$;
ROLLBACK;

\echo '== CASE 12: save_recurring_deposit metadata-only edit preserves rd_ledger_summary (expect OK)'
BEGIN;
INSERT INTO public.rd_ledger_summary (rd_id, agent_id, facts_version, projected_on, open_items)
VALUES (:'rd_id', :'owner', 99, '2026-07-20', '[]'::jsonb)
ON CONFLICT (rd_id) DO UPDATE SET facts_version = 99;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'owner', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_rec RECORD;
  v_summary_count BIGINT;
BEGIN
  SELECT d.*, ai.customer_id INTO v_rec
  FROM public.recurring_deposits d
  JOIN public.account_identities ai ON ai.id = d.id
  JOIN public.rd_ledger_summary s ON s.rd_id = d.id AND s.facts_version = 99
  LIMIT 1;

  PERFORM public.save_recurring_deposit(
    v_rec.id, v_rec.customer_id, v_rec.status, v_rec.scheme_type,
    '999888777', '99', v_rec.installment_amount, v_rec.interest_rate,
    v_rec.term_years, v_rec.term_months, v_rec.start_date,
    '[{"name":"Kept Nominee","relationship":"Son","percentage":100}]'::jsonb,
    v_rec.initial_paid_installments, v_rec.opening_receivable
  );

  SELECT count(*) INTO v_summary_count
  FROM public.rd_ledger_summary
  WHERE rd_id = v_rec.id AND facts_version = 99;

  ASSERT v_summary_count = 1, 'CASE 12 FAILED: metadata-only edit deleted rd_ledger_summary';
END $$;
ROLLBACK;

\echo '== CASE 13: enum columns reject tokens no shipped client can decode (check_violation 23514)'
-- The Dart models decode these columns strictly, and one undecodable row makes a whole list
-- unloadable. The vocabularies are owned by the Dart enums; the CHECKs mirror them
-- (test/core/sql_enum_contract_test.dart fails if the two lists drift apart).
BEGIN;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'owner', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_customer_id UUID := (SELECT id FROM public.customers WHERE agent_id = auth.uid() LIMIT 1);
  v_otd_id UUID := gen_random_uuid();
  v_rd_id UUID := (SELECT ai.id FROM public.account_identities ai WHERE ai.account_type = 'RD' AND ai.agent_id = auth.uid() LIMIT 1);
  v_caught BOOLEAN;
BEGIN
  -- 13a. Known tokens are accepted end to end.
  PERFORM public.save_one_time_deposit(
    v_otd_id, v_customer_id, 'active', 'timeDeposit', 'TD-ENUM-OK',
    100000, 7.50, 5, 0, '2026-01-15',
    '[{"name":"Known Nominee","relationship":"SonInLaw","percentage":100}]'::jsonb
  );
  PERFORM public.set_deposit_status(v_otd_id, 'closed');
  INSERT INTO public.rd_transactions (rd_id, agent_id, paid_date, amount, payment_mode)
    VALUES (v_rd_id, auth.uid(), '2026-08-01', 500, 'bankTransfer');

  -- 13b. Unknown deposit status.
  v_caught := FALSE;
  BEGIN
    PERFORM public.set_deposit_status(v_otd_id, 'prematurelyClosed');
  EXCEPTION WHEN check_violation THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 13b FAILED: an unknown deposit status was stored';

  -- 13c. Unknown scheme type.
  v_caught := FALSE;
  BEGIN
    PERFORM public.save_one_time_deposit(
      gen_random_uuid(), v_customer_id, 'active', 'seniorCitizenSavingsScheme', 'SCSS-001',
      100000, 8.20, 5, 0, '2026-01-15', '[]'::jsonb
    );
  EXCEPTION WHEN check_violation THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 13c FAILED: an unknown one-time scheme type was stored';

  -- 13d. Nominee relationship in the wrong case (`son` instead of `Son`) and an unknown one.
  v_caught := FALSE;
  BEGIN
    PERFORM public.save_one_time_deposit(
      gen_random_uuid(), v_customer_id, 'active', 'timeDeposit', 'TD-REL-CASE',
      100000, 7.50, 5, 0, '2026-01-15',
      '[{"name":"Wrong Case","relationship":"son","percentage":100}]'::jsonb
    );
  EXCEPTION WHEN check_violation THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 13d FAILED: a wrongly-cased nominee relationship was stored';

  v_caught := FALSE;
  BEGIN
    PERFORM public.save_one_time_deposit(
      gen_random_uuid(), v_customer_id, 'active', 'timeDeposit', 'TD-REL-NEW',
      100000, 7.50, 5, 0, '2026-01-15',
      '[{"name":"Legal Guardian","relationship":"legalGuardian","percentage":100}]'::jsonb
    );
  EXCEPTION WHEN check_violation THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 13d FAILED: an unknown nominee relationship was stored';

  -- 13e. Unknown payment mode.
  v_caught := FALSE;
  BEGIN
    INSERT INTO public.rd_transactions (rd_id, agent_id, paid_date, amount, payment_mode)
      VALUES (v_rd_id, auth.uid(), '2026-08-01', 500, 'neft');
  EXCEPTION WHEN check_violation THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 13e FAILED: an unknown payment mode was stored';
END $$;
ROLLBACK;

-- 13f. The same holds for recurring deposits (status and scheme type), written directly.
BEGIN;
DO $$
DECLARE
  v_rd_id UUID := (SELECT id FROM public.recurring_deposits LIMIT 1);
  v_caught BOOLEAN;
BEGIN
  v_caught := FALSE;
  BEGIN
    UPDATE public.recurring_deposits SET status = 'suspended' WHERE id = v_rd_id;
  EXCEPTION WHEN check_violation THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 13f FAILED: an unknown RD status was stored';

  v_caught := FALSE;
  BEGIN
    UPDATE public.recurring_deposits SET scheme_type = 'RD' WHERE id = v_rd_id;
  EXCEPTION WHEN check_violation THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 13f FAILED: a short-code RD scheme type was stored';
END $$;
ROLLBACK;

\echo '== CASE 14: ON UPDATE CASCADE on agent_profiles.id cascades to all RD ledger tables (expect OK)'
BEGIN;
INSERT INTO auth.users (instance_id,id,aud,role,email,raw_user_meta_data,confirmation_token,recovery_token,email_change_token_new,email_change)
VALUES ('00000000-0000-0000-0000-000000000000','eeeeeeee-0000-4000-8000-000000000099','authenticated','authenticated','relocated@example.com','{}','','','','')
ON CONFLICT (id) DO NOTHING;
DELETE FROM public.agent_profiles WHERE id = 'eeeeeeee-0000-4000-8000-000000000099';
INSERT INTO public.rd_ledger_summary (rd_id, agent_id, facts_version, projected_on, open_items)
VALUES (:'rd_id', :'owner', 7, '2026-07-20', '[]'::jsonb)
ON CONFLICT (rd_id) DO UPDATE SET facts_version = 7;
UPDATE public.agent_profiles SET id = 'eeeeeeee-0000-4000-8000-000000000099' WHERE id = :'owner';
DO $$
DECLARE
  v_po BIGINT := (SELECT count(*) FROM public.rd_po_deposits WHERE agent_id = 'eeeeeeee-0000-4000-8000-000000000099');
  v_abs BIGINT := (SELECT count(*) FROM public.rd_fee_absorptions WHERE agent_id = 'eeeeeeee-0000-4000-8000-000000000099');
  v_sum BIGINT := (SELECT count(*) FROM public.rd_ledger_summary WHERE agent_id = 'eeeeeeee-0000-4000-8000-000000000099');
BEGIN
  ASSERT v_po > 0 AND v_abs > 0 AND v_sum > 0,
    'CASE 14 FAILED: agent_profiles.id update did not cascade to RD ledger tables';
END $$;
ROLLBACK;

\echo '== CASE 15: log_client_error truncates oversized payloads, enforces RLS, and blocks anon'
BEGIN;
INSERT INTO auth.users (instance_id,id,aud,role,email,raw_user_meta_data,confirmation_token,recovery_token,email_change_token_new,email_change)
VALUES ('00000000-0000-0000-0000-000000000000','dddddddd-0000-4000-8000-000000000002','authenticated','authenticated','other-agent@example.com','{}','','','','')
ON CONFLICT (id) DO NOTHING;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'owner', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_err_len INT;
  v_stack_len INT;
BEGIN
  PERFORM public.log_client_error('web', repeat('E', 1500), repeat('S', 9000), '2.4.0');
  SELECT char_length(error_message), char_length(stack_trace)
  INTO v_err_len, v_stack_len
  FROM public.app_error_logs
  WHERE agent_id = auth.uid()
  ORDER BY created_at DESC
  LIMIT 1;
  ASSERT v_err_len = 1000 AND v_stack_len = 8000,
    'CASE 15a FAILED: expected log_client_error to truncate oversized error and stack payloads';
END $$;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'other', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_visible BIGINT;
BEGIN
  SELECT count(*) INTO v_visible FROM public.app_error_logs;
  ASSERT v_visible = 0, 'CASE 15b FAILED: other agent must not read owner error logs';
END $$;
SET LOCAL ROLE anon;
DO $$
DECLARE
  v_caught BOOLEAN := FALSE;
BEGIN
  BEGIN
    PERFORM public.log_client_error('web', 'anon error', NULL, NULL);
  EXCEPTION WHEN insufficient_privilege THEN
    v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 15c FAILED: anon must not execute log_client_error';
END $$;
ROLLBACK;

\echo '== CASE 16: ON DELETE RESTRICT (23503) protects Customers with deposits and RDs with ledger facts'
BEGIN;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'owner', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_customer_with_deposit UUID := (
    SELECT ai.customer_id FROM public.account_identities ai
    WHERE ai.agent_id = auth.uid() AND ai.account_type IN ('OTD', 'RD')
    LIMIT 1
  );
  v_rd_with_facts UUID := gen_random_uuid();
  v_empty_rd UUID := gen_random_uuid();
  v_caught_customer BOOLEAN := FALSE;
  v_caught_rd BOOLEAN := FALSE;
BEGIN
  -- 16a: Deleting a customer who owns an OTD/RD must fail with 23503 foreign_key_violation.
  BEGIN
    DELETE FROM public.customers WHERE id = v_customer_with_deposit;
  EXCEPTION WHEN foreign_key_violation THEN
    v_caught_customer := TRUE;
  END;
  ASSERT v_caught_customer,
    'CASE 16a FAILED: expected foreign_key_violation (23503) when deleting customer with deposits';

  -- 16b: Deleting an RD with recorded ledger facts must fail with 23503 foreign_key_violation.
  PERFORM public.save_recurring_deposit(
    v_rd_with_facts, v_customer_with_deposit, 'active', 'recurringDeposit',
    'RD-RESTRICT-1', '901', 1000, 6.70, 5, 0, '2026-01-01', '[]'::jsonb, 0, 0
  );
  INSERT INTO public.rd_transactions (rd_id, agent_id, paid_date, amount, payment_mode)
    VALUES (v_rd_with_facts, auth.uid(), '2026-01-10', 1000, 'cash');

  BEGIN
    DELETE FROM public.account_identities WHERE id = v_rd_with_facts;
  EXCEPTION WHEN foreign_key_violation THEN
    v_caught_rd := TRUE;
  END;
  ASSERT v_caught_rd,
    'CASE 16b FAILED: expected foreign_key_violation (23503) when deleting RD with transactions';

  -- 16c: Deleting an RD with zero facts (even with summary cache + nominees) cascades cleanly.
  PERFORM public.save_recurring_deposit(
    v_empty_rd, v_customer_with_deposit, 'active', 'recurringDeposit',
    'RD-EMPTY-1', '902', 1000, 6.70, 5, 0, '2026-01-01',
    '[{"name":"Test Nominee","relationship":"Wife","percentage":100}]'::jsonb, 0, 0
  );
  INSERT INTO public.rd_ledger_summary (rd_id, agent_id, facts_version, projected_on, open_items)
    VALUES (v_empty_rd, auth.uid(), 1, '2026-01-01', '[]'::jsonb);

  DELETE FROM public.account_identities WHERE id = v_empty_rd;
  ASSERT NOT EXISTS (SELECT 1 FROM public.recurring_deposits WHERE id = v_empty_rd),
    'CASE 16c FAILED: expected empty RD (cache + nominees only) to delete cleanly';
END $$;
ROLLBACK;

\echo '== CASE 17: Case-insensitive UNIQUE email on agent_profiles & partial UNIQUE SB per customer (23505)'
BEGIN;
DO $$
DECLARE
  -- Pick an agent that owns a customer: a database with more than one agent profile
  -- (e.g. a local stack after a Google sign-in) may hold profiles with no customers.
  v_owner UUID := (
    SELECT p.id FROM public.agent_profiles p
    WHERE p.email IS NOT NULL
      AND EXISTS (SELECT 1 FROM public.customers c WHERE c.agent_id = p.id)
    ORDER BY p.created_at, p.id
    LIMIT 1
  );
  v_existing_email TEXT := (SELECT email FROM public.agent_profiles WHERE id = v_owner);
  v_customer_id UUID := (
    SELECT id FROM public.customers WHERE agent_id = v_owner ORDER BY created_at, id LIMIT 1
  );
  v_caught_email BOOLEAN := FALSE;
  v_caught_sb BOOLEAN := FALSE;
BEGIN
  INSERT INTO auth.users (instance_id,id,aud,role,email,raw_user_meta_data,confirmation_token,recovery_token,email_change_token_new,email_change)
  VALUES ('00000000-0000-0000-0000-000000000000','ffffffff-0000-4000-8000-000000000077','authenticated','authenticated','unique-probe@example.com','{}','','','','')
  ON CONFLICT (id) DO NOTHING;

  BEGIN
    UPDATE public.agent_profiles
    SET email = upper(v_existing_email)
    WHERE id = 'ffffffff-0000-4000-8000-000000000077';
  EXCEPTION WHEN unique_violation THEN
    v_caught_email := TRUE;
  END;
  ASSERT v_caught_email,
    'CASE 17a FAILED: expected unique_violation (23505) on case-insensitive duplicate agent email';

  INSERT INTO public.account_identities (id, customer_id, agent_id, account_type)
  VALUES (gen_random_uuid(), v_customer_id, v_owner, 'SB')
  ON CONFLICT DO NOTHING;

  BEGIN
    INSERT INTO public.account_identities (id, customer_id, agent_id, account_type)
    VALUES (gen_random_uuid(), v_customer_id, v_owner, 'SB');
  EXCEPTION WHEN unique_violation THEN
    v_caught_sb := TRUE;
  END;
  ASSERT v_caught_sb,
    'CASE 17b FAILED: expected unique_violation (23505) on second SB account for same customer';
END $$;
ROLLBACK;

\echo '== CASE 18: NUMERIC(12,2)/NUMERIC(5,2) precision & physical sign bounds (23514)'
BEGIN;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'owner', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_customer_id UUID := (SELECT id FROM public.customers WHERE agent_id = auth.uid() LIMIT 1);
  v_rd_id UUID := (SELECT ai.id FROM public.account_identities ai WHERE ai.account_type = 'RD' AND ai.agent_id = auth.uid() LIMIT 1);
  v_caught_neg_principal BOOLEAN := FALSE;
  v_caught_bad_pct BOOLEAN := FALSE;
  v_po_id UUID := gen_random_uuid();
  v_fee NUMERIC;
BEGIN
  BEGIN
    PERFORM public.save_one_time_deposit(
      gen_random_uuid(), v_customer_id, 'active', 'timeDeposit',
      'TD-NEG', 0, 7.50, 5, 0, '2026-01-01', '[]'::jsonb
    );
  EXCEPTION WHEN check_violation THEN
    v_caught_neg_principal := TRUE;
  END;
  ASSERT v_caught_neg_principal,
    'CASE 18a FAILED: expected check_violation (23514) on non-positive principal_amount';

  BEGIN
    PERFORM public.save_one_time_deposit(
      gen_random_uuid(), v_customer_id, 'active', 'timeDeposit',
      'TD-PCT', 10000, 7.50, 5, 0, '2026-01-01',
      '[{"name":"Bad Share","relationship":"Son","percentage":105}]'::jsonb
    );
  EXCEPTION WHEN check_violation THEN
    v_caught_bad_pct := TRUE;
  END;
  ASSERT v_caught_bad_pct,
    'CASE 18b FAILED: expected check_violation (23514) on nominee percentage > 100';

  INSERT INTO public.rd_po_deposits (id, rd_id, agent_id, deposited_on, installment_count, fee_paid, amount)
    VALUES (v_po_id, v_rd_id, auth.uid(), '2026-09-10', 1, 2.50, 252.50);
  SELECT fee_paid INTO v_fee FROM public.rd_po_deposits WHERE id = v_po_id;
  ASSERT v_fee = 2.50, 'CASE 18c FAILED: expected exact paise round-trip (2.50) in NUMERIC(12,2)';
END $$;
ROLLBACK;

\echo '== CASE 19: privilege lockdown holds for objects that do not exist yet'
-- 19a. A function created in `public` AFTER the migrations must not be callable by anyone
--      until a migration grants it. PUBLIC's EXECUTE on new functions is a global default,
--      so a per-schema ALTER DEFAULT PRIVILEGES cannot remove it.
BEGIN;
CREATE FUNCTION public.contract_probe_fn() RETURNS int LANGUAGE sql AS 'SELECT 1';
DO $$
BEGIN
  ASSERT NOT has_function_privilege('anon', 'public.contract_probe_fn()', 'execute'),
    'CASE 19a FAILED: a new function in public is executable by anon';
  ASSERT NOT has_function_privilege('authenticated', 'public.contract_probe_fn()', 'execute'),
    'CASE 19a FAILED: a new function in public is executable by authenticated without a grant';
END $$;
ROLLBACK;

-- 19b. No existing function in `public` is executable by anon, and the functions
--      authenticated may call are exactly the documented client surface.
DO $$
DECLARE
  v_anon TEXT;
  v_authenticated TEXT;
BEGIN
  SELECT string_agg(p.proname, ', ' ORDER BY p.proname) INTO v_anon
  FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE n.nspname = 'public' AND has_function_privilege('anon', p.oid, 'execute');
  ASSERT v_anon IS NULL,
    format('CASE 19b FAILED: functions in public executable by anon: %s', v_anon);

  SELECT string_agg(p.proname, ', ' ORDER BY p.proname) INTO v_authenticated
  FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE n.nspname = 'public' AND has_function_privilege('authenticated', p.oid, 'execute');
  ASSERT v_authenticated =
    'apply_rd_ledger_change, delete_customer, delete_deposit_extension, is_admin, list_agents_for_admin, '
    'log_admin_acting_as_event, log_client_error, '
    'save_customer_with_sb_account, save_deposit_extension, save_one_time_deposit, save_recurring_deposit, set_deposit_status',
    format('CASE 19b FAILED: unexpected functions executable by authenticated: %s', v_authenticated);
END $$;

-- 19c. Every table in `public` has row-level security enabled.
DO $$
DECLARE
  v_without_rls TEXT;
BEGIN
  SELECT string_agg(c.relname, ', ' ORDER BY c.relname) INTO v_without_rls
  FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = 'public' AND c.relkind = 'r' AND NOT c.relrowsecurity;
  ASSERT v_without_rls IS NULL,
    format('CASE 19c FAILED: tables in public without RLS: %s', v_without_rls);
END $$;

-- 19d. Zero overloaded functions in `public` (prevents PostgREST overload ambiguity).
DO $$
DECLARE
  v_overloaded TEXT;
BEGIN
  SELECT string_agg(proname, ', ' ORDER BY proname) INTO v_overloaded
  FROM (
    SELECT p.proname
    FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
    GROUP BY p.proname
    HAVING count(*) > 1
  ) dup;
  ASSERT v_overloaded IS NULL,
    format('CASE 19d FAILED: overloaded functions in public: %s', v_overloaded);
END $$;

\echo '== CASE 20: delete_customer removes a customer with its savings account, or nothing at all'
\set lonely 'cccccccc-0000-4000-8000-000000000020'
BEGIN;
INSERT INTO auth.users (instance_id,id,aud,role,email,raw_user_meta_data,confirmation_token,recovery_token,email_change_token_new,email_change)
VALUES ('00000000-0000-0000-0000-000000000000','dddddddd-0000-4000-8000-000000000002','authenticated','authenticated','other-agent@example.com','{}','','','','')
ON CONFLICT (id) DO NOTHING;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'owner', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_with_deposit UUID := (
    SELECT ai.customer_id FROM public.account_identities ai
    WHERE ai.agent_id = auth.uid() AND ai.account_type IN ('OTD', 'RD')
    LIMIT 1
  );
  v_caught BOOLEAN := FALSE;
BEGIN
  -- 20a. A customer with deposits is refused, and the savings account is still there.
  INSERT INTO public.account_identities (id, customer_id, agent_id, account_type)
    VALUES (gen_random_uuid(), v_with_deposit, auth.uid(), 'SB')
    ON CONFLICT DO NOTHING;
  BEGIN
    PERFORM public.delete_customer(v_with_deposit);
  EXCEPTION WHEN foreign_key_violation THEN
    v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 20a FAILED: expected 23503 when deleting a customer who has deposits';
  ASSERT EXISTS (
    SELECT 1 FROM public.account_identities
    WHERE customer_id = v_with_deposit AND account_type = 'SB'
  ), 'CASE 20a FAILED: a refused delete removed the savings account';

  -- A customer with only a savings account and a nominee, used by 20b and 20c.
  PERFORM public.save_customer_with_sb_account(
    'cccccccc-0000-4000-8000-000000000020', 'Lonely Customer', '9876543210',
    NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'SB-LONELY-1',
    '[{"name":"Only Nominee","relationship":"Son","percentage":100}]'::jsonb
  );
END $$;

-- 20b. Another agent calling it on this customer deletes nothing (RLS applies: SECURITY INVOKER).
SELECT set_config('request.jwt.claims', json_build_object('sub', :'other', 'role', 'authenticated')::text, true) \gset junk
SELECT public.delete_customer(:'lonely') \gset junk
SELECT set_config('request.jwt.claims', json_build_object('sub', :'owner', 'role', 'authenticated')::text, true) \gset junk
DO $$
BEGIN
  ASSERT EXISTS (SELECT 1 FROM public.customers WHERE id = 'cccccccc-0000-4000-8000-000000000020'),
    'CASE 20b FAILED: another agent deleted this customer';

  -- 20c. The owner deletes the customer, its savings account and nominees in one call.
  PERFORM public.delete_customer('cccccccc-0000-4000-8000-000000000020');
  ASSERT NOT EXISTS (SELECT 1 FROM public.customers WHERE id = 'cccccccc-0000-4000-8000-000000000020'),
    'CASE 20c FAILED: customer was not deleted';
  ASSERT NOT EXISTS (
    SELECT 1 FROM public.account_identities WHERE customer_id = 'cccccccc-0000-4000-8000-000000000020'
  ), 'CASE 20c FAILED: savings account identity was left behind';
END $$;
ROLLBACK;

\echo '== CASE 21: apply_rd_ledger_change stores facts and summaries together, or nothing'
BEGIN;
INSERT INTO auth.users (instance_id,id,aud,role,email,raw_user_meta_data,confirmation_token,recovery_token,email_change_token_new,email_change)
VALUES ('00000000-0000-0000-0000-000000000000','dddddddd-0000-4000-8000-000000000002','authenticated','authenticated','other-agent@example.com','{}','','','','')
ON CONFLICT (id) DO NOTHING;
SELECT set_config('test.target_rd', :'rd_id', true) \gset junk
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'owner', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_rd UUID := current_setting('test.target_rd')::uuid;
  v_tx UUID := 'aaaaaaaa-0000-4000-8000-000000000021';
  v_po UUID := 'bbbbbbbb-0000-4000-8000-000000000021';
  v_tx_before BIGINT;
  v_caught BOOLEAN;
  v_amount NUMERIC;
  v_through INTEGER;
BEGIN
  SELECT count(*) INTO v_tx_before FROM public.rd_transactions WHERE rd_id = v_rd;

  -- 21a. One call stores a payment, a PO event, an absorbed fee and the summary.
  PERFORM public.apply_rd_ledger_change(
    p_upsert_transactions => jsonb_build_array(jsonb_build_object(
      'id', v_tx, 'rd_id', v_rd, 'paid_date', '2026-09-01', 'amount', 700, 'payment_mode', 'upi')),
    p_insert_po_deposits => jsonb_build_array(jsonb_build_object(
      'id', v_po, 'rd_id', v_rd, 'deposited_on', '2026-09-02', 'installment_count', 2,
      'fee_paid', 20, 'amount', 2020, 'batch_id', 'cccccccc-0000-4000-8000-000000000021')),
    p_upsert_fee_absorptions => jsonb_build_array(jsonb_build_object(
      'rd_id', v_rd, 'installment_no', 59, 'amount', 5, 'absorbed_on', '2026-09-02')),
    p_summaries => jsonb_build_array(jsonb_build_object(
      'rd_id', v_rd, 'facts_version', 777, 'projected_on', '2026-09-02',
      'deposited_through_no', 41, 'open_items', '[{"installment_no":41}]'::jsonb))
  );
  ASSERT EXISTS (SELECT 1 FROM public.rd_transactions WHERE id = v_tx AND agent_id = auth.uid()),
    'CASE 21a FAILED: payment was not stored with the session agent_id';
  ASSERT EXISTS (SELECT 1 FROM public.rd_po_deposits WHERE id = v_po AND installment_count = 2),
    'CASE 21a FAILED: PO event was not stored';
  ASSERT EXISTS (SELECT 1 FROM public.rd_fee_absorptions WHERE rd_id = v_rd AND installment_no = 59),
    'CASE 21a FAILED: fee absorption was not stored';
  SELECT deposited_through_no INTO v_through FROM public.rd_ledger_summary WHERE rd_id = v_rd AND facts_version = 777;
  ASSERT v_through = 41, 'CASE 21a FAILED: summary was not stored';

  -- 21b. Sending the same change again changes nothing; a re-sent payment is an update and a
  --      re-sent PO event with different content is ignored (events are facts).
  PERFORM public.apply_rd_ledger_change(
    p_upsert_transactions => jsonb_build_array(jsonb_build_object(
      'id', v_tx, 'rd_id', v_rd, 'paid_date', '2026-09-01', 'amount', 900, 'payment_mode', 'cash')),
    p_insert_po_deposits => jsonb_build_array(jsonb_build_object(
      'id', v_po, 'rd_id', v_rd, 'deposited_on', '2026-09-03', 'installment_count', 5, 'amount', 5000))
  );
  ASSERT (SELECT count(*) FROM public.rd_transactions WHERE rd_id = v_rd) = v_tx_before + 1,
    'CASE 21b FAILED: a re-sent payment created a second row';
  SELECT amount INTO v_amount FROM public.rd_transactions WHERE id = v_tx;
  ASSERT v_amount = 900, 'CASE 21b FAILED: a re-sent payment did not update the stored one';
  ASSERT (SELECT installment_count FROM public.rd_po_deposits WHERE id = v_po) = 2,
    'CASE 21b FAILED: a re-sent PO event overwrote the stored fact';

  -- 21c. If any part is invalid, nothing from that call is stored.
  v_caught := FALSE;
  BEGIN
    PERFORM public.apply_rd_ledger_change(
      p_upsert_transactions => jsonb_build_array(jsonb_build_object(
        'id', 'aaaaaaaa-0000-4000-8000-0000000000ff', 'rd_id', v_rd,
        'paid_date', '2026-09-05', 'amount', 100, 'payment_mode', 'cash')),
      p_insert_po_deposits => jsonb_build_array(jsonb_build_object(
        'id', 'bbbbbbbb-0000-4000-8000-0000000000ff', 'rd_id', v_rd,
        'deposited_on', '2026-09-05', 'installment_count', 0, 'amount', 0))
    );
  EXCEPTION WHEN check_violation THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 21c FAILED: expected the zero-installment PO event to be rejected';
  ASSERT NOT EXISTS (SELECT 1 FROM public.rd_transactions WHERE id = 'aaaaaaaa-0000-4000-8000-0000000000ff'),
    'CASE 21c FAILED: the payment was stored although the same call failed';

  -- 21d. Deletes and the summary rewrite are one unit too.
  PERFORM public.apply_rd_ledger_change(
    p_delete_transaction_ids => ARRAY[v_tx],
    p_delete_po_deposit_ids => ARRAY[v_po],
    p_delete_fee_absorptions => jsonb_build_array(jsonb_build_object('rd_id', v_rd, 'installment_no', 59)),
    p_summaries => jsonb_build_array(jsonb_build_object(
      'rd_id', v_rd, 'facts_version', 778, 'projected_on', '2026-09-06'))
  );
  ASSERT NOT EXISTS (SELECT 1 FROM public.rd_transactions WHERE id = v_tx),
    'CASE 21d FAILED: payment was not deleted';
  ASSERT NOT EXISTS (SELECT 1 FROM public.rd_po_deposits WHERE id = v_po),
    'CASE 21d FAILED: PO event was not deleted';
  ASSERT NOT EXISTS (SELECT 1 FROM public.rd_fee_absorptions WHERE rd_id = v_rd AND installment_no = 59),
    'CASE 21d FAILED: fee absorption was not deleted';
  ASSERT (SELECT facts_version FROM public.rd_ledger_summary WHERE rd_id = v_rd) = 778,
    'CASE 21d FAILED: summary was not rewritten';
END $$;

-- 21e. Another agent cannot write facts on this account through the function, and nothing
--      from the refused call is stored (row-level security applies: SECURITY INVOKER).
SELECT set_config('request.jwt.claims', json_build_object('sub', :'other', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_rd UUID := current_setting('test.target_rd')::uuid;
  v_caught BOOLEAN := FALSE;
BEGIN
  BEGIN
    PERFORM public.apply_rd_ledger_change(
      p_upsert_transactions => jsonb_build_array(jsonb_build_object(
        'id', 'aaaaaaaa-0000-4000-8000-0000000000ee', 'rd_id', v_rd,
        'paid_date', '2026-09-05', 'amount', 100, 'payment_mode', 'cash'))
    );
  EXCEPTION WHEN insufficient_privilege THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 21e FAILED: another agent wrote a payment on this account';
END $$;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'owner', 'role', 'authenticated')::text, true) \gset junk
DO $$
BEGIN
  ASSERT NOT EXISTS (SELECT 1 FROM public.rd_transactions WHERE id = 'aaaaaaaa-0000-4000-8000-0000000000ee'),
    'CASE 21e FAILED: the refused payment is visible to the owner';
END $$;
ROLLBACK;

-- 21f. anon cannot call it at all.
BEGIN;
SET LOCAL ROLE anon;
DO $$
DECLARE
  v_caught BOOLEAN := FALSE;
BEGIN
  BEGIN
    PERFORM public.apply_rd_ledger_change();
  EXCEPTION WHEN insufficient_privilege THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 21f FAILED: anon executed apply_rd_ledger_change';
END $$;
ROLLBACK;

\echo '== CASE 22: Admin acting-as CRUD, cross-agent isolation, and audit logging'
BEGIN;
INSERT INTO auth.users (instance_id,id,aud,role,email,raw_user_meta_data,confirmation_token,recovery_token,email_change_token_new,email_change)
VALUES
  ('00000000-0000-0000-0000-000000000000','dddddddd-0000-4000-8000-000000000002','authenticated','authenticated','other-agent@example.com','{}','','','',''),
  ('00000000-0000-4000-0000-000000000000','eeeeeeee-0000-4000-8000-000000000003','authenticated','authenticated','admin-actor@example.com','{}','','','','')
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.user_roles (user_id, role)
VALUES ('eeeeeeee-0000-4000-8000-000000000003', 'admin')
ON CONFLICT (user_id, role) DO NOTHING;

SELECT set_config('test.target_owner', :'owner', true) \gset junk
SELECT set_config('test.target_rd', :'rd_id', true) \gset junk
SELECT set_config('test.target_customer', :'customer_id', true) \gset junk

-- 22a. Non-admin cannot pass p_agent_id of another agent to any write RPC, list agents, or log admin events.
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'other', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_owner UUID := current_setting('test.target_owner')::uuid;
  v_rd UUID := current_setting('test.target_rd')::uuid;
  v_cust UUID := current_setting('test.target_customer')::uuid;
  v_caught BOOLEAN;
BEGIN
  v_caught := FALSE;
  BEGIN
    PERFORM public.save_customer_with_sb_account(
      p_id => 'cccccccc-0000-4000-8000-000000000022',
      p_name => 'Unauthorized Customer',
      p_phone => '9999999999',
      p_agent_id => v_owner
    );
  EXCEPTION WHEN insufficient_privilege THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 22a FAILED: non-admin saved customer for another agent';

  v_caught := FALSE;
  BEGIN
    PERFORM public.save_one_time_deposit(
      p_id => gen_random_uuid(), p_customer_id => v_cust, p_status => 'active',
      p_scheme_type => 'timeDeposit', p_principal_amount => 1000, p_interest_rate => 7.5,
      p_term_years => 5, p_term_months => 0, p_start_date => '2026-09-01',
      p_nominees => '[]'::jsonb, p_agent_id => v_owner
    );
  EXCEPTION WHEN insufficient_privilege THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 22a FAILED: non-admin saved OTD for another agent';

  v_caught := FALSE;
  BEGIN
    PERFORM public.save_recurring_deposit(
      p_id => gen_random_uuid(), p_customer_id => v_cust, p_status => 'active',
      p_scheme_type => 'recurringDeposit', p_installment_amount => 1000, p_interest_rate => 6.7,
      p_term_years => 5, p_term_months => 0, p_start_date => '2026-09-01',
      p_nominees => '[]'::jsonb, p_initial_paid_installments => 0, p_opening_receivable => 0,
      p_agent_id => v_owner
    );
  EXCEPTION WHEN insufficient_privilege THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 22a FAILED: non-admin saved RD for another agent';

  v_caught := FALSE;
  BEGIN
    PERFORM public.set_deposit_status(v_rd, 'closed', v_owner);
  EXCEPTION WHEN insufficient_privilege THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 22a FAILED: non-admin changed deposit status for another agent';

  v_caught := FALSE;
  BEGIN
    PERFORM public.delete_customer(v_cust, v_owner);
  EXCEPTION WHEN insufficient_privilege THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 22a FAILED: non-admin deleted customer for another agent';

  v_caught := FALSE;
  BEGIN
    PERFORM public.apply_rd_ledger_change(
      p_upsert_transactions => jsonb_build_array(jsonb_build_object(
        'id', 'aaaaaaaa-0000-4000-8000-000000000022', 'rd_id', v_rd,
        'paid_date', '2026-09-01', 'amount', 500, 'payment_mode', 'cash')),
      p_agent_id => v_owner
    );
  EXCEPTION WHEN insufficient_privilege THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 22a FAILED: non-admin wrote ledger for another agent';

  v_caught := FALSE;
  BEGIN
    PERFORM * FROM public.list_agents_for_admin();
  EXCEPTION WHEN insufficient_privilege THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 22a FAILED: non-admin listed agents';

  v_caught := FALSE;
  BEGIN
    PERFORM public.log_admin_acting_as_event(v_owner, 'start');
  EXCEPTION WHEN insufficient_privilege THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 22a FAILED: non-admin logged acting-as event';
END $$;

-- 22b. Admin acting as target owner can CRUD customer, OTD, RD, status, and ledger;
--      rows are stamped with target owner's agent_id and audit logs record admin_id.
SELECT set_config('request.jwt.claims', json_build_object('sub', 'eeeeeeee-0000-4000-8000-000000000003', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_owner UUID := current_setting('test.target_owner')::uuid;
  v_other UUID := 'dddddddd-0000-4000-8000-000000000002'::uuid;
  v_admin UUID := 'eeeeeeee-0000-4000-8000-000000000003'::uuid;
  v_rd UUID := current_setting('test.target_rd')::uuid;
  v_cust UUID := 'cccccccc-0000-4000-8000-000000000022';
  v_otd UUID := 'cccccccc-0000-4000-8000-000000000023';
  v_new_rd UUID := 'cccccccc-0000-4000-8000-000000000024';
  v_other_cust UUID := 'cccccccc-0000-4000-8000-000000000025';
  v_other_rd UUID := 'cccccccc-0000-4000-8000-000000000026';
  v_tx UUID := 'aaaaaaaa-0000-4000-8000-000000000022';
  v_po UUID := 'bbbbbbbb-0000-4000-8000-000000000022';
  v_missing_agent UUID := gen_random_uuid();
  v_caught BOOLEAN;
BEGIN
  -- Admin can list agents.
  ASSERT (SELECT count(*) FROM public.list_agents_for_admin()) >= 2,
    'CASE 22b FAILED: admin could not list agents';

  -- Admin logs session start; invalid action rejected by CHECK.
  PERFORM public.log_admin_acting_as_event(v_owner, 'start');
  v_caught := FALSE;
  BEGIN
    PERFORM public.log_admin_acting_as_event(v_owner, 'invalid_action');
  EXCEPTION WHEN check_violation THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 22b FAILED: invalid audit action was stored';

  -- Admin creates customer + SB for target owner.
  PERFORM public.save_customer_with_sb_account(
    p_id => v_cust, p_name => 'Admin Created Customer', p_phone => '9876500022',
    p_sb_account_number => 'SB-ADM-22', p_nominees => '[{"name":"Nom","relationship":"Son","percentage":100}]'::jsonb,
    p_agent_id => v_owner
  );
  ASSERT EXISTS (SELECT 1 FROM public.customers WHERE id = v_cust AND agent_id = v_owner),
    'CASE 22b FAILED: customer was not stamped with target owner agent_id';
  ASSERT EXISTS (
    SELECT 1 FROM public.account_identities
    WHERE customer_id = v_cust AND account_type = 'SB' AND agent_id = v_owner
  ), 'CASE 22b FAILED: SB account identity was not stamped with target owner agent_id';

  -- Admin creates OTD + toggles status for target owner.
  PERFORM public.save_one_time_deposit(
    p_id => v_otd, p_customer_id => v_cust, p_status => 'active',
    p_scheme_type => 'timeDeposit', p_account_no => 'OTD-ADM-22',
    p_principal_amount => 10000, p_interest_rate => 7.5, p_term_years => 5, p_term_months => 0,
    p_start_date => '2026-09-01', p_nominees => '[]'::jsonb, p_agent_id => v_owner
  );
  PERFORM public.set_deposit_status(v_otd, 'closed', v_owner);
  ASSERT (SELECT status FROM public.one_time_deposits WHERE id = v_otd) = 'closed',
    'CASE 22b FAILED: admin could not toggle deposit status';

  -- Admin creates RD for target owner.
  PERFORM public.save_recurring_deposit(
    p_id => v_new_rd, p_customer_id => v_cust, p_status => 'active',
    p_scheme_type => 'recurringDeposit', p_account_no => 'RD-ADM-22', p_serial_no => '22',
    p_installment_amount => 1000, p_interest_rate => 6.7, p_term_years => 5, p_term_months => 0,
    p_start_date => '2026-09-01', p_nominees => '[]'::jsonb,
    p_initial_paid_installments => 0, p_opening_receivable => 0, p_agent_id => v_owner
  );
  ASSERT EXISTS (
    SELECT 1 FROM public.account_identities WHERE id = v_new_rd AND account_type = 'RD' AND agent_id = v_owner
  ), 'CASE 22b FAILED: RD was not stamped with target owner agent_id';

  -- Admin writes ledger facts (tx + PO deposit + absorption) + summary for target owner's RD.
  PERFORM public.apply_rd_ledger_change(
    p_upsert_transactions => jsonb_build_array(jsonb_build_object(
      'id', v_tx, 'rd_id', v_rd, 'paid_date', '2026-09-01', 'amount', 600, 'payment_mode', 'upi')),
    p_insert_po_deposits => jsonb_build_array(jsonb_build_object(
      'id', v_po, 'rd_id', v_rd, 'deposited_on', '2026-09-02', 'installment_count', 1, 'amount', 600)),
    p_upsert_fee_absorptions => jsonb_build_array(jsonb_build_object(
      'rd_id', v_rd, 'installment_no', 58, 'amount', 10, 'absorbed_on', '2026-09-02')),
    p_summaries => jsonb_build_array(jsonb_build_object(
      'rd_id', v_rd, 'facts_version', 901, 'projected_on', '2026-09-01')),
    p_agent_id => v_owner
  );
  ASSERT EXISTS (SELECT 1 FROM public.rd_transactions WHERE id = v_tx AND agent_id = v_owner),
    'CASE 22b FAILED: ledger tx was not stamped with target owner agent_id';
  ASSERT EXISTS (SELECT 1 FROM public.rd_po_deposits WHERE id = v_po AND agent_id = v_owner),
    'CASE 22b FAILED: ledger PO deposit was not stamped with target owner agent_id';
  ASSERT EXISTS (
    SELECT 1 FROM public.rd_fee_absorptions WHERE rd_id = v_rd AND installment_no = 58 AND agent_id = v_owner
  ), 'CASE 22b FAILED: ledger fee absorption was not stamped with target owner agent_id';
  ASSERT (SELECT facts_version FROM public.rd_ledger_summary WHERE rd_id = v_rd) = 901,
    'CASE 22b FAILED: ledger summary was not updated by admin';

  -- Direct rd_ledger_summary upsert (used by ensureSummaries when edits unlocked) enforces owner match.
  INSERT INTO public.rd_ledger_summary (rd_id, agent_id, facts_version, projected_on, open_items)
    VALUES (v_rd, v_owner, 902, '2026-09-02', '[]'::jsonb)
    ON CONFLICT (rd_id) DO UPDATE SET facts_version = EXCLUDED.facts_version;
  ASSERT (SELECT facts_version FROM public.rd_ledger_summary WHERE rd_id = v_rd) = 902,
    'CASE 22b FAILED: admin direct rd_ledger_summary upsert for owner failed';

  v_caught := FALSE;
  BEGIN
    INSERT INTO public.rd_ledger_summary (rd_id, agent_id, facts_version, projected_on, open_items)
      VALUES (v_rd, v_admin, 903, '2026-09-02', '[]'::jsonb)
      ON CONFLICT (rd_id) DO UPDATE SET agent_id = EXCLUDED.agent_id, facts_version = EXCLUDED.facts_version;
  EXCEPTION WHEN insufficient_privilege THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 22b FAILED: admin stamped own agent_id onto target owner rd_ledger_summary';

  -- 22c. Cross-agent isolation & unknown target agent validation.
  v_caught := FALSE;
  BEGIN
    PERFORM public.apply_rd_ledger_change(
      p_upsert_transactions => jsonb_build_array(jsonb_build_object(
        'id', 'aaaaaaaa-0000-4000-8000-000000000029', 'rd_id', v_rd,
        'paid_date', '2026-09-02', 'amount', 100, 'payment_mode', 'cash')),
      p_agent_id => v_other
    );
  EXCEPTION WHEN insufficient_privilege THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 22c FAILED: admin stamped mismatched agent_id onto another agent RD';

  -- Cross-agent PK collision on rd_transactions ON CONFLICT DO UPDATE must fail with 42501.
  PERFORM public.save_customer_with_sb_account(
    p_id => v_other_cust, p_name => 'Other Agent Customer', p_phone => '9876500025',
    p_agent_id => v_other
  );
  PERFORM public.save_recurring_deposit(
    p_id => v_other_rd, p_customer_id => v_other_cust, p_status => 'active',
    p_scheme_type => 'recurringDeposit', p_account_no => 'RD-OTH-26', p_serial_no => '26',
    p_installment_amount => 500, p_interest_rate => 6.7, p_term_years => 5, p_term_months => 0,
    p_start_date => '2026-09-01', p_nominees => '[]'::jsonb,
    p_initial_paid_installments => 0, p_opening_receivable => 0, p_agent_id => v_other
  );
  v_caught := FALSE;
  BEGIN
    PERFORM public.apply_rd_ledger_change(
      p_upsert_transactions => jsonb_build_array(jsonb_build_object(
        'id', v_tx, 'rd_id', v_other_rd,
        'paid_date', '2026-09-03', 'amount', 9999, 'payment_mode', 'cash')),
      p_agent_id => v_other
    );
  EXCEPTION WHEN insufficient_privilege THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 22c FAILED: cross-agent rd_transactions PK collision overwrote another agent tx';
  ASSERT (SELECT amount FROM public.rd_transactions WHERE id = v_tx) = 600,
    'CASE 22c FAILED: target owner tx amount was mutated by cross-agent collision';

  -- Cross-agent save/status calls with mismatched p_agent_id must fail with 42501.
  v_caught := FALSE;
  BEGIN
    PERFORM public.save_customer_with_sb_account(
      p_id => v_cust, p_name => 'Hijacked', p_phone => '9876500022', p_agent_id => v_other
    );
  EXCEPTION WHEN insufficient_privilege THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 22c FAILED: admin updated v_owner customer while acting as v_other';

  v_caught := FALSE;
  BEGIN
    PERFORM public.save_one_time_deposit(
      p_id => gen_random_uuid(), p_customer_id => v_cust, p_status => 'active',
      p_scheme_type => 'timeDeposit', p_principal_amount => 5000, p_interest_rate => 7.5,
      p_term_years => 5, p_term_months => 0, p_start_date => '2026-09-01',
      p_nominees => '[]'::jsonb, p_agent_id => v_other
    );
  EXCEPTION WHEN insufficient_privilege THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 22c FAILED: admin attached OTD to v_owner customer while acting as v_other';

  v_caught := FALSE;
  BEGIN
    PERFORM public.save_recurring_deposit(
      p_id => gen_random_uuid(), p_customer_id => v_cust, p_status => 'active',
      p_scheme_type => 'recurringDeposit', p_installment_amount => 1000, p_interest_rate => 6.7,
      p_term_years => 5, p_term_months => 0, p_start_date => '2026-09-01',
      p_nominees => '[]'::jsonb, p_initial_paid_installments => 0, p_opening_receivable => 0,
      p_agent_id => v_other
    );
  EXCEPTION WHEN insufficient_privilege THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 22c FAILED: admin attached RD to v_owner customer while acting as v_other';

  v_caught := FALSE;
  BEGIN
    PERFORM public.set_deposit_status(v_otd, 'active', v_other);
  EXCEPTION WHEN insufficient_privilege THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 22c FAILED: admin updated v_owner deposit status while acting as v_other';

  -- Unknown p_agent_id must raise no_data_found (P0002) consistently across RPCs.
  v_caught := FALSE;
  BEGIN
    PERFORM public.save_customer_with_sb_account(
      p_id => gen_random_uuid(), p_name => 'Ghost', p_agent_id => v_missing_agent
    );
  EXCEPTION WHEN no_data_found THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 22c FAILED: save_customer_with_sb_account did not raise no_data_found for missing target agent';

  v_caught := FALSE;
  BEGIN
    PERFORM public.delete_customer(v_cust, v_missing_agent);
  EXCEPTION WHEN no_data_found THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 22c FAILED: delete_customer did not raise no_data_found for missing target agent';

  v_caught := FALSE;
  BEGIN
    PERFORM public.apply_rd_ledger_change(p_agent_id => v_missing_agent);
  EXCEPTION WHEN no_data_found THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 22c FAILED: apply_rd_ledger_change did not raise no_data_found for missing target agent';

  v_caught := FALSE;
  BEGIN
    PERFORM public.log_admin_acting_as_event(v_missing_agent, 'start');
  EXCEPTION WHEN no_data_found THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 22c FAILED: log_admin_acting_as_event did not raise no_data_found for missing target agent';

  -- Deleting OTD & empty RD then customer as target owner succeeds; wrong p_agent_id is a no-op with no audit row.
  DELETE FROM public.account_identities WHERE id IN (v_otd, v_new_rd) AND agent_id = v_owner;
  PERFORM public.delete_customer(v_cust, v_other);
  ASSERT EXISTS (SELECT 1 FROM public.customers WHERE id = v_cust),
    'CASE 22c FAILED: delete_customer with wrong p_agent_id deleted target customer';
  ASSERT NOT EXISTS (
    SELECT 1 FROM public.admin_audit_logs
    WHERE target_agent_id = v_other AND action = 'rpc:delete_customer' AND record_id = v_cust
  ), 'CASE 22c FAILED: no-op delete_customer wrote a misleading audit row';

  PERFORM public.delete_customer(v_cust, v_owner);
  ASSERT NOT EXISTS (SELECT 1 FROM public.customers WHERE id = v_cust),
    'CASE 22b FAILED: admin could not delete customer for target owner';

  -- 22d. Audit trail recorded admin_id (not target) for session & RPC mutations, and direct mutations are blocked.
  ASSERT EXISTS (
    SELECT 1 FROM public.admin_audit_logs
    WHERE admin_id = v_admin AND target_agent_id = v_owner AND action = 'start'
  ), 'CASE 22d FAILED: start audit row missing';
  ASSERT EXISTS (
    SELECT 1 FROM public.admin_audit_logs
    WHERE admin_id = v_admin AND target_agent_id = v_owner AND action = 'rpc:save_customer_with_sb_account' AND record_id = v_cust
  ), 'CASE 22d FAILED: save_customer audit row missing';
  ASSERT EXISTS (
    SELECT 1 FROM public.admin_audit_logs
    WHERE admin_id = v_admin AND target_agent_id = v_owner AND action = 'rpc:save_one_time_deposit' AND record_id = v_otd
  ), 'CASE 22d FAILED: save_one_time_deposit audit row missing';
  ASSERT EXISTS (
    SELECT 1 FROM public.admin_audit_logs
    WHERE admin_id = v_admin AND target_agent_id = v_owner AND action = 'rpc:save_recurring_deposit' AND record_id = v_new_rd
  ), 'CASE 22d FAILED: save_recurring_deposit audit row missing';
  ASSERT EXISTS (
    SELECT 1 FROM public.admin_audit_logs
    WHERE admin_id = v_admin AND target_agent_id = v_owner AND action = 'rpc:set_deposit_status' AND record_id = v_otd
  ), 'CASE 22d FAILED: set_deposit_status audit row missing';
  ASSERT EXISTS (
    SELECT 1 FROM public.admin_audit_logs
    WHERE admin_id = v_admin AND target_agent_id = v_owner AND action = 'rpc:apply_rd_ledger_change'
  ), 'CASE 22d FAILED: ledger rpc audit row missing';
  ASSERT EXISTS (
    SELECT 1 FROM public.admin_audit_logs
    WHERE admin_id = v_admin AND target_agent_id = v_owner AND action = 'rpc:delete_customer' AND record_id = v_cust
  ), 'CASE 22d FAILED: delete_customer audit row missing';

  v_caught := FALSE;
  BEGIN
    INSERT INTO public.admin_audit_logs (admin_id, target_agent_id, action)
    VALUES (v_admin, v_owner, 'start');
  EXCEPTION WHEN insufficient_privilege THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 22d FAILED: authenticated directly inserted into admin_audit_logs';

  v_caught := FALSE;
  BEGIN
    UPDATE public.admin_audit_logs SET action = 'end' WHERE target_agent_id = v_owner;
  EXCEPTION WHEN insufficient_privilege THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 22d FAILED: authenticated directly updated admin_audit_logs';

  v_caught := FALSE;
  BEGIN
    DELETE FROM public.admin_audit_logs WHERE target_agent_id = v_owner;
  EXCEPTION WHEN insufficient_privilege THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 22d FAILED: authenticated directly deleted from admin_audit_logs';

  v_caught := FALSE;
  BEGIN
    TRUNCATE TABLE public.admin_audit_logs;
  EXCEPTION WHEN insufficient_privilege THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 22d FAILED: authenticated truncated admin_audit_logs';
END $$;

-- 22e. Non-admin cannot read admin_audit_logs, and anon is blocked from admin RPCs & audit table.
SELECT set_config('request.jwt.claims', json_build_object('sub', :'other', 'role', 'authenticated')::text, true) \gset junk
DO $$
BEGIN
  ASSERT (SELECT count(*) FROM public.admin_audit_logs) = 0,
    'CASE 22e FAILED: non-admin read rows from admin_audit_logs';
END $$;

SET LOCAL ROLE anon;
DO $$
DECLARE
  v_owner UUID := current_setting('test.target_owner')::uuid;
  v_caught BOOLEAN;
BEGIN
  v_caught := FALSE;
  BEGIN
    PERFORM * FROM public.list_agents_for_admin();
  EXCEPTION WHEN insufficient_privilege THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 22e FAILED: anon executed list_agents_for_admin';

  v_caught := FALSE;
  BEGIN
    PERFORM public.log_admin_acting_as_event(v_owner, 'start');
  EXCEPTION WHEN insufficient_privilege THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 22e FAILED: anon executed log_admin_acting_as_event';

  v_caught := FALSE;
  BEGIN
    PERFORM count(*) FROM public.admin_audit_logs;
  EXCEPTION WHEN insufficient_privilege THEN v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 22e FAILED: anon read admin_audit_logs';
END $$;

-- 22f. ON UPDATE CASCADE on admin_audit_logs.target_agent_id supports JIT profile linking.
RESET ROLE;
INSERT INTO auth.users (instance_id,id,aud,role,email,raw_user_meta_data,confirmation_token,recovery_token,email_change_token_new,email_change)
VALUES ('00000000-0000-0000-0000-000000000000','eeeeeeee-0000-4000-8000-000000000098','authenticated','authenticated','relocated-audit@example.com','{}','','','','')
ON CONFLICT (id) DO NOTHING;
DELETE FROM public.agent_profiles WHERE id = 'eeeeeeee-0000-4000-8000-000000000098';
UPDATE public.agent_profiles SET id = 'eeeeeeee-0000-4000-8000-000000000098' WHERE id = :'owner';
DO $$
BEGIN
  ASSERT EXISTS (
    SELECT 1 FROM public.admin_audit_logs
    WHERE target_agent_id = 'eeeeeeee-0000-4000-8000-000000000098' AND action = 'start'
  ), 'CASE 22f FAILED: agent_profiles.id update did not cascade to admin_audit_logs.target_agent_id';
END $$;
ROLLBACK;

\echo '== CASE 23: agent_profiles profile metadata update, agency_types CHECK, and cross-agent RLS =='
BEGIN;
INSERT INTO auth.users (instance_id,id,aud,role,email,raw_user_meta_data,confirmation_token,recovery_token,email_change_token_new,email_change)
VALUES ('00000000-0000-4000-8000-000000000000','dddddddd-0000-4000-8000-000000000002','authenticated','authenticated','other-agent@example.com','{}','','','','')
ON CONFLICT (id) DO NOTHING;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'owner', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_owner UUID := auth.uid();
  v_caught BOOLEAN := FALSE;
  v_phone TEXT;
  v_address TEXT;
  v_dob DATE;
  v_branch TEXT;
  v_types TEXT[];
  v_mpkby_no TEXT;
  v_mpkby_exp DATE;
  v_sas_no TEXT;
  v_sas_exp DATE;
  v_pan TEXT;
  v_aadhaar TEXT;
  v_sb TEXT;
  v_notes TEXT;
BEGIN
  UPDATE public.agent_profiles
  SET name = 'Updated Agent Name',
      agency_code = 'DOP-777',
      phone = '9988776655',
      address = '42 Residency Road',
      date_of_birth = DATE '1980-05-12',
      post_office_branch = 'Jayanagar HPO',
      agency_types = ARRAY['mpkby', 'sas']::text[],
      mpkby_license_no = 'MPKBY-101',
      mpkby_valid_until = DATE '2028-03-31',
      sas_license_no = 'SAS-202',
      sas_valid_until = DATE '2027-09-30',
      pan_number = 'ABCDE1234F',
      aadhaar_number = '123456789012',
      commission_sb_account = '0100088899',
      notes = 'Counter 2'
  WHERE id = v_owner;

  SELECT phone, address, date_of_birth, post_office_branch, agency_types,
         mpkby_license_no, mpkby_valid_until, sas_license_no, sas_valid_until,
         pan_number, aadhaar_number, commission_sb_account, notes
  INTO v_phone, v_address, v_dob, v_branch, v_types,
       v_mpkby_no, v_mpkby_exp, v_sas_no, v_sas_exp,
       v_pan, v_aadhaar, v_sb, v_notes
  FROM public.agent_profiles
  WHERE id = v_owner;

  ASSERT v_phone = '9988776655' AND v_address = '42 Residency Road'
    AND v_dob = DATE '1980-05-12' AND v_branch = 'Jayanagar HPO'
    AND v_types = ARRAY['mpkby', 'sas']::text[] AND v_mpkby_no = 'MPKBY-101'
    AND v_mpkby_exp = DATE '2028-03-31' AND v_sas_no = 'SAS-202'
    AND v_sas_exp = DATE '2027-09-30' AND v_pan = 'ABCDE1234F'
    AND v_aadhaar = '123456789012' AND v_sb = '0100088899'
    AND v_notes = 'Counter 2',
    'CASE 23a FAILED: owner could not update own agent_profiles metadata';

  BEGIN
    UPDATE public.agent_profiles SET agency_types = ARRAY['INVALID_TYPE']::text[] WHERE id = v_owner;
  EXCEPTION WHEN check_violation THEN
    v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 23b FAILED: expected check_violation on invalid agency_types';
END $$;

-- 23c. Another non-admin agent cannot update owner's agent_profiles row (0 rows affected).
SELECT set_config('test.owner_id', :'owner', true) \gset junk
SELECT set_config('request.jwt.claims', json_build_object('sub', :'other', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_owner UUID := current_setting('test.owner_id')::uuid;
  v_updated INT;
BEGIN
  UPDATE public.agent_profiles
  SET agency_code = 'HIJACKED'
  WHERE id = v_owner;
  GET DIAGNOSTICS v_updated = ROW_COUNT;
  ASSERT v_updated = 0, 'CASE 23c FAILED: cross-agent UPDATE on agent_profiles affected rows';
END $$;
ROLLBACK;

\echo '== CASE 24: Deposit lifecycle (discontinued RD, closure audit metadata, legacy 3-arg RPC) =='
BEGIN;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'owner', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_owner UUID := auth.uid();
  v_customer_id UUID := (SELECT id FROM public.customers WHERE agent_id = auth.uid() LIMIT 1);
  v_rd_id UUID := gen_random_uuid();
  v_otd_id UUID := gen_random_uuid();
  v_rd_row RECORD;
  v_otd_row RECORD;
  v_caught BOOLEAN;
BEGIN
  PERFORM public.save_recurring_deposit(
    v_rd_id, v_customer_id, 'active', 'recurringDeposit',
    'RD-LIFE-24', '924', 1000, 6.70, 5, 0, '2026-01-10', '[]'::jsonb, 0, 0
  );
  PERFORM public.save_one_time_deposit(
    v_otd_id, v_customer_id, 'active', 'timeDeposit',
    'OTD-LIFE-24', 50000, 7.50, 5, 0, '2026-01-10', '[]'::jsonb
  );

  -- 24a. RD can be set to 'discontinued' with discontinued_at and revived to 'active' clearing it.
  PERFORM public.set_deposit_status(
    p_id => v_rd_id,
    p_status => 'discontinued',
    p_discontinued_at => DATE '2026-06-15'
  );
  SELECT status, discontinued_at, closed_at, closure_reason, closure_notes
  INTO v_rd_row
  FROM public.recurring_deposit_details_view
  WHERE id = v_rd_id;
  ASSERT v_rd_row.status = 'discontinued'
    AND v_rd_row.discontinued_at = DATE '2026-06-15'
    AND v_rd_row.closed_at IS NULL
    AND v_rd_row.closure_reason IS NULL
    AND v_rd_row.closure_notes IS NULL,
    'CASE 24a FAILED: RD discontinued status or discontinued_at not persisted in view';

  PERFORM public.set_deposit_status(p_id => v_rd_id, p_status => 'active');
  SELECT status, discontinued_at
  INTO v_rd_row
  FROM public.recurring_deposit_details_view
  WHERE id = v_rd_id;
  ASSERT v_rd_row.status = 'active' AND v_rd_row.discontinued_at IS NULL,
    'CASE 24a FAILED: reviving RD to active did not clear discontinued_at';

  -- 24b. OTD rejects 'discontinued' with check_violation (23514).
  v_caught := FALSE;
  BEGIN
    PERFORM public.set_deposit_status(v_otd_id, 'discontinued');
  EXCEPTION WHEN check_violation THEN
    v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 24b FAILED: OTD accepted discontinued status';

  -- 24c. 'closed' persists closed_at, closure_reason, closure_notes (and keeps discontinued_at on RD),
  --      and rejects invalid closure_reason with check_violation (23514).
  PERFORM public.set_deposit_status(
    p_id => v_rd_id,
    p_status => 'discontinued',
    p_discontinued_at => DATE '2026-07-01'
  );
  PERFORM public.set_deposit_status(
    p_id => v_rd_id,
    p_status => 'closed',
    p_closed_at => DATE '2026-08-20',
    p_closure_reason => 'premature',
    p_closure_notes => 'Closed after discontinuation'
  );
  SELECT status, discontinued_at, closed_at, closure_reason, closure_notes
  INTO v_rd_row
  FROM public.recurring_deposit_details_view
  WHERE id = v_rd_id;
  ASSERT v_rd_row.status = 'closed'
    AND v_rd_row.discontinued_at = DATE '2026-07-01'
    AND v_rd_row.closed_at = DATE '2026-08-20'
    AND v_rd_row.closure_reason = 'premature'
    AND v_rd_row.closure_notes = 'Closed after discontinuation',
    'CASE 24c FAILED: RD closure columns or preserved discontinued_at mismatch';

  PERFORM public.set_deposit_status(
    p_id => v_otd_id,
    p_status => 'closed',
    p_closed_at => DATE '2026-08-25',
    p_closure_reason => 'handedOff',
    p_closure_notes => 'Transferred to another agent'
  );
  SELECT status, closed_at, closure_reason, closure_notes
  INTO v_otd_row
  FROM public.one_time_deposit_details_view
  WHERE id = v_otd_id;
  ASSERT v_otd_row.status = 'closed'
    AND v_otd_row.closed_at = DATE '2026-08-25'
    AND v_otd_row.closure_reason = 'handedOff'
    AND v_otd_row.closure_notes = 'Transferred to another agent',
    'CASE 24c FAILED: OTD closure columns not persisted in view';

  v_caught := FALSE;
  BEGIN
    PERFORM public.set_deposit_status(
      p_id => v_rd_id,
      p_status => 'closed',
      p_closed_at => DATE '2026-08-20',
      p_closure_reason => 'unknownReason'
    );
  EXCEPTION WHEN check_violation THEN
    v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 24c FAILED: invalid RD closure_reason was stored';

  v_caught := FALSE;
  BEGIN
    PERFORM public.set_deposit_status(
      p_id => v_otd_id,
      p_status => 'closed',
      p_closed_at => DATE '2026-08-25',
      p_closure_reason => 'unknownReason'
    );
  EXCEPTION WHEN check_violation THEN
    v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 24c FAILED: invalid OTD closure_reason was stored';

  -- 24d. Reopening 'closed' -> 'active' clears closure columns (and discontinued_at on RD).
  PERFORM public.set_deposit_status(v_rd_id, 'active');
  SELECT status, discontinued_at, closed_at, closure_reason, closure_notes
  INTO v_rd_row
  FROM public.recurring_deposit_details_view
  WHERE id = v_rd_id;
  ASSERT v_rd_row.status = 'active'
    AND v_rd_row.discontinued_at IS NULL
    AND v_rd_row.closed_at IS NULL
    AND v_rd_row.closure_reason IS NULL
    AND v_rd_row.closure_notes IS NULL,
    'CASE 24d FAILED: reopening RD to active did not clear lifecycle/closure columns';

  PERFORM public.set_deposit_status(v_otd_id, 'active');
  SELECT status, closed_at, closure_reason, closure_notes
  INTO v_otd_row
  FROM public.one_time_deposit_details_view
  WHERE id = v_otd_id;
  ASSERT v_otd_row.status = 'active'
    AND v_otd_row.closed_at IS NULL
    AND v_otd_row.closure_reason IS NULL
    AND v_otd_row.closure_notes IS NULL,
    'CASE 24d FAILED: reopening OTD to active did not clear closure columns';

  -- 24e. Legacy 3-arg set_deposit_status(id, 'closed', owner) still works, and save_* RPCs persist lifecycle fields.
  PERFORM public.set_deposit_status(v_rd_id, 'closed', v_owner);
  ASSERT (SELECT status FROM public.recurring_deposits WHERE id = v_rd_id) = 'closed',
    'CASE 24e FAILED: legacy 3-arg set_deposit_status(id, closed, owner) did not close RD';

  PERFORM public.save_recurring_deposit(
    p_id => v_rd_id, p_customer_id => v_customer_id, p_status => 'closed',
    p_scheme_type => 'recurringDeposit', p_account_no => 'RD-LIFE-24', p_serial_no => '924',
    p_installment_amount => 1000, p_interest_rate => 6.70, p_term_years => 5, p_term_months => 0,
    p_start_date => DATE '2026-01-10', p_nominees => '[]'::jsonb,
    p_initial_paid_installments => 0, p_opening_receivable => 0, p_agent_id => v_owner,
    p_discontinued_at => DATE '2026-06-10', p_closed_at => DATE '2026-09-01',
    p_closure_reason => 'matured', p_closure_notes => 'Saved via RPC'
  );
  SELECT discontinued_at, closed_at, closure_reason, closure_notes
  INTO v_rd_row
  FROM public.recurring_deposits
  WHERE id = v_rd_id;
  ASSERT v_rd_row.discontinued_at = DATE '2026-06-10'
    AND v_rd_row.closed_at = DATE '2026-09-01'
    AND v_rd_row.closure_reason = 'matured'
    AND v_rd_row.closure_notes = 'Saved via RPC',
    'CASE 24e FAILED: save_recurring_deposit did not persist lifecycle columns';

  PERFORM public.save_one_time_deposit(
    p_id => v_otd_id, p_customer_id => v_customer_id, p_status => 'closed',
    p_scheme_type => 'timeDeposit', p_account_no => 'OTD-LIFE-24',
    p_principal_amount => 50000, p_interest_rate => 7.50, p_term_years => 5, p_term_months => 0,
    p_start_date => DATE '2026-01-10', p_nominees => '[]'::jsonb, p_agent_id => v_owner,
    p_closed_at => DATE '2026-09-02', p_closure_reason => 'matured',
    p_closure_notes => 'OTD saved via RPC'
  );
  SELECT closed_at, closure_reason, closure_notes
  INTO v_otd_row
  FROM public.one_time_deposits
  WHERE id = v_otd_id;
  ASSERT v_otd_row.closed_at = DATE '2026-09-02'
    AND v_otd_row.closure_reason = 'matured'
    AND v_otd_row.closure_notes = 'OTD saved via RPC',
    'CASE 24e FAILED: save_one_time_deposit did not persist closure columns';
END $$;
ROLLBACK;

\echo '== CASE 25: Deposit extensions (RD +5Y, TD +Tenure, CHECKs, cross-agent RLS, admin audit) =='
BEGIN;
INSERT INTO auth.users (instance_id,id,aud,role,email,raw_user_meta_data,confirmation_token,recovery_token,email_change_token_new,email_change)
VALUES
  ('00000000-0000-0000-0000-000000000000','dddddddd-0000-4000-8000-000000000002','authenticated','authenticated','other-agent@example.com','{}','','','',''),
  ('00000000-0000-4000-0000-000000000000','eeeeeeee-0000-4000-8000-000000000003','authenticated','authenticated','admin-actor@example.com','{}','','','','')
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.user_roles (user_id, role)
VALUES ('eeeeeeee-0000-4000-8000-000000000003', 'admin')
ON CONFLICT (user_id, role) DO NOTHING;

SELECT set_config('test.ext_owner', :'owner', true) \gset junk

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'owner', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_customer_id UUID := (SELECT id FROM public.customers WHERE agent_id = auth.uid() LIMIT 1);
  v_rd_id UUID := 'cccccccc-0000-4000-8000-000000000025';
  v_otd_id UUID := 'cccccccc-0000-4000-8000-000000000026';
  v_ext_rd_1 UUID := 'aaaaaaaa-0000-4000-8000-000000000025';
  v_ext_rd_2 UUID := 'aaaaaaaa-0000-4000-8000-000000000026';
  v_ext_td_1 UUID := 'bbbbbbbb-0000-4000-8000-000000000025';
  v_exts JSONB;
  v_caught BOOLEAN;
BEGIN
  PERFORM public.save_recurring_deposit(
    v_rd_id, v_customer_id, 'active', 'recurringDeposit',
    'RD-EXT-25', '925', 1000, 6.70, 5, 0, '2021-01-10', '[]'::jsonb, 0, 0
  );
  PERFORM public.save_one_time_deposit(
    v_otd_id, v_customer_id, 'active', 'timeDeposit',
    'OTD-EXT-25', 50000, 7.50, 5, 0, '2021-01-10', '[]'::jsonb
  );

  -- 25a. Saving & deleting RD extensions (withDeposits / withoutDeposits) appears ordered by extension_no.
  PERFORM public.save_deposit_extension(
    p_id => v_ext_rd_2,
    p_account_id => v_rd_id,
    p_extension_no => 2,
    p_extended_from_date => DATE '2031-01-10',
    p_added_years => 5,
    p_added_months => 0,
    p_interest_rate => 6.70,
    p_rd_mode => 'withoutDeposits',
    p_notes => 'Second 5Y retention'
  );
  PERFORM public.save_deposit_extension(
    p_id => v_ext_rd_1,
    p_account_id => v_rd_id,
    p_extension_no => 1,
    p_extended_from_date => DATE '2026-01-10',
    p_added_years => 5,
    p_added_months => 0,
    p_interest_rate => 6.70,
    p_rd_mode => 'withDeposits',
    p_notes => 'First 5Y extension'
  );

  SELECT extensions INTO v_exts
  FROM public.recurring_deposit_details_view
  WHERE id = v_rd_id;

  ASSERT jsonb_array_length(v_exts) = 2
    AND (v_exts->0->>'id')::uuid = v_ext_rd_1
    AND (v_exts->0->>'extension_no')::int = 1
    AND v_exts->0->>'extended_from_date' = '2026-01-10'
    AND (v_exts->0->>'added_years')::int = 5
    AND (v_exts->0->>'added_months')::int = 0
    AND (v_exts->0->>'interest_rate')::numeric = 6.70
    AND v_exts->0->>'rd_mode' = 'withDeposits'
    AND v_exts->0->>'notes' = 'First 5Y extension'
    AND v_exts->0 ? 'created_at'
    AND (v_exts->1->>'id')::uuid = v_ext_rd_2
    AND (v_exts->1->>'extension_no')::int = 2
    AND v_exts->1->>'rd_mode' = 'withoutDeposits',
    'CASE 25a FAILED: RD extensions not aggregated or not ordered by extension_no in view';

  PERFORM public.delete_deposit_extension(p_id => v_ext_rd_2);
  SELECT extensions INTO v_exts
  FROM public.recurring_deposit_details_view
  WHERE id = v_rd_id;
  ASSERT jsonb_array_length(v_exts) = 1
    AND (v_exts->0->>'id')::uuid = v_ext_rd_1,
    'CASE 25a FAILED: delete_deposit_extension did not remove RD extension from view';

  -- 25b. Saving TD extension (rd_mode = NULL) appears in one_time_deposit_details_view.extensions.
  PERFORM public.save_deposit_extension(
    p_id => v_ext_td_1,
    p_account_id => v_otd_id,
    p_extension_no => 1,
    p_extended_from_date => DATE '2026-01-10',
    p_added_years => 5,
    p_added_months => 0,
    p_interest_rate => 7.50,
    p_rd_mode => NULL,
    p_notes => 'TD 5Y renewal'
  );
  SELECT extensions INTO v_exts
  FROM public.one_time_deposit_details_view
  WHERE id = v_otd_id;
  ASSERT jsonb_array_length(v_exts) = 1
    AND (v_exts->0->>'id')::uuid = v_ext_td_1
    AND (v_exts->0->>'extension_no')::int = 1
    AND (v_exts->0->>'added_years')::int = 5
    AND (v_exts->0->>'interest_rate')::numeric = 7.50
    AND (v_exts->0->>'rd_mode') IS NULL
    AND v_exts->0->>'notes' = 'TD 5Y renewal',
    'CASE 25b FAILED: TD extension not persisted in one_time_deposit_details_view';

  -- 25c. Invalid rd_mode rejected by deposit_extensions_rd_mode_check (23514).
  v_caught := FALSE;
  BEGIN
    PERFORM public.save_deposit_extension(
      p_id => gen_random_uuid(),
      p_account_id => v_rd_id,
      p_extension_no => 3,
      p_extended_from_date => DATE '2036-01-10',
      p_added_years => 5,
      p_added_months => 0,
      p_interest_rate => 6.70,
      p_rd_mode => 'invalidMode'
    );
  EXCEPTION WHEN check_violation THEN
    v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 25c FAILED: invalid rd_mode was accepted by deposit_extensions_rd_mode_check';
END $$;

-- 25d. Cross-agent save_deposit_extension and delete_deposit_extension rejected with insufficient_privilege.
SELECT set_config('request.jwt.claims', json_build_object('sub', :'other', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_rd_id UUID := 'cccccccc-0000-4000-8000-000000000025';
  v_ext_rd_1 UUID := 'aaaaaaaa-0000-4000-8000-000000000025';
  v_caught BOOLEAN;
BEGIN
  v_caught := FALSE;
  BEGIN
    PERFORM public.save_deposit_extension(
      p_id => gen_random_uuid(),
      p_account_id => v_rd_id,
      p_extension_no => 2,
      p_extended_from_date => DATE '2031-01-10',
      p_added_years => 5,
      p_added_months => 0,
      p_interest_rate => 6.70,
      p_rd_mode => 'withDeposits'
    );
  EXCEPTION WHEN insufficient_privilege THEN
    v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 25d FAILED: cross-agent save_deposit_extension was not rejected';

  v_caught := FALSE;
  BEGIN
    PERFORM public.delete_deposit_extension(p_id => v_ext_rd_1);
  EXCEPTION WHEN insufficient_privilege THEN
    v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 25d FAILED: cross-agent delete_deposit_extension was not rejected';
END $$;

-- 25e. Admin acting-as logs rpc:save_deposit_extension & rpc:delete_deposit_extension in admin_audit_logs.
SELECT set_config('request.jwt.claims', json_build_object('sub', 'eeeeeeee-0000-4000-8000-000000000003', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_owner UUID := current_setting('test.ext_owner')::uuid;
  v_admin UUID := 'eeeeeeee-0000-4000-8000-000000000003'::uuid;
  v_rd_id UUID := 'cccccccc-0000-4000-8000-000000000025';
  v_admin_ext_id UUID := 'aaaaaaaa-0000-4000-8000-000000000029';
BEGIN
  PERFORM public.save_deposit_extension(
    p_id => v_admin_ext_id,
    p_account_id => v_rd_id,
    p_extension_no => 2,
    p_extended_from_date => DATE '2031-01-10',
    p_added_years => 5,
    p_added_months => 0,
    p_interest_rate => 6.70,
    p_rd_mode => 'withoutDeposits',
    p_notes => 'Admin acting-as extension',
    p_agent_id => v_owner
  );
  ASSERT EXISTS (
    SELECT 1 FROM public.admin_audit_logs
    WHERE admin_id = v_admin
      AND target_agent_id = v_owner
      AND action = 'rpc:save_deposit_extension'
      AND record_id = v_admin_ext_id
  ), 'CASE 25e FAILED: rpc:save_deposit_extension audit row missing';

  PERFORM public.delete_deposit_extension(
    p_id => v_admin_ext_id,
    p_agent_id => v_owner
  );
  ASSERT EXISTS (
    SELECT 1 FROM public.admin_audit_logs
    WHERE admin_id = v_admin
      AND target_agent_id = v_owner
      AND action = 'rpc:delete_deposit_extension'
      AND record_id = v_admin_ext_id
  ), 'CASE 25e FAILED: rpc:delete_deposit_extension audit row missing';
END $$;
ROLLBACK;

-- ------------------------------------------------------------------------------------------
-- CASE 26: Structural Integrity Triggers & Atomic `rd_ledger_summary` Cache Invalidation
-- ------------------------------------------------------------------------------------------
BEGIN;
SELECT set_config('test.int_owner', :'owner', true) \gset junk
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'owner', 'role', 'authenticated')::text, true) \gset junk

DO $$
DECLARE
  v_owner UUID := current_setting('test.int_owner')::uuid;
  v_cust UUID := 'aaaaaaaa-0000-4000-8000-000000000026';
  v_rd_free UUID := 'bbbbbbbb-0000-4000-8000-000000000026';
  v_rd_facts UUID := 'cccccccc-0000-4000-8000-000000000026';
  v_otd_ext UUID := 'dddddddd-0000-4000-8000-000000000026';
  v_ext_rd UUID := 'eeeeeeee-0000-4000-8000-000000000026';
  v_ext_otd UUID := 'ffffffff-0000-4000-8000-000000000026';
  v_caught BOOLEAN;
  v_stale BOOLEAN;
BEGIN
  PERFORM public.save_customer_with_sb_account(
    p_id => v_cust,
    p_name => 'Integrity Guard Customer'
  );

  -- Create fact-free RD and seed a cached summary row
  PERFORM public.save_recurring_deposit(
    p_id => v_rd_free,
    p_customer_id => v_cust,
    p_status => 'active',
    p_scheme_type => 'recurringDeposit',
    p_account_no => '0200099926',
    p_installment_amount => 1000,
    p_interest_rate => 6.70,
    p_term_years => 5,
    p_term_months => 0,
    p_start_date => DATE '2025-01-10',
    p_initial_paid_installments => 10
  );
  INSERT INTO public.rd_ledger_summary (rd_id, agent_id, facts_version, projected_on, paid_through_no, open_items)
  VALUES (v_rd_free, v_owner, 0, DATE '2026-12-05', 10, '[]'::jsonb);

  -- 26a. Fact-free RD: lowering initial_paid_installments deletes rd_ledger_summary atomically.
  PERFORM public.save_recurring_deposit(
    p_id => v_rd_free,
    p_customer_id => v_cust,
    p_status => 'active',
    p_scheme_type => 'recurringDeposit',
    p_account_no => '0200099926',
    p_installment_amount => 1000,
    p_interest_rate => 6.70,
    p_term_years => 5,
    p_term_months => 0,
    p_start_date => DATE '2025-01-10',
    p_initial_paid_installments => 6
  );
  ASSERT NOT EXISTS (SELECT 1 FROM public.rd_ledger_summary WHERE rd_id = v_rd_free),
    'CASE 26a FAILED: fact-free RD summary was not deleted after initial_paid_installments edit';

  -- 26b. Fact-bearing RD: status & extension edits mark is_stale = true; apply_rd_ledger_change clears it.
  PERFORM public.save_recurring_deposit(
    p_id => v_rd_facts,
    p_customer_id => v_cust,
    p_status => 'active',
    p_scheme_type => 'recurringDeposit',
    p_account_no => '0200099927',
    p_installment_amount => 1000,
    p_interest_rate => 6.70,
    p_term_years => 5,
    p_term_months => 0,
    p_start_date => DATE '2021-01-10',
    p_initial_paid_installments => 55
  );
  PERFORM public.apply_rd_ledger_change(
    p_upsert_transactions => jsonb_build_array(jsonb_build_object(
      'id', gen_random_uuid(),
      'rd_id', v_rd_facts,
      'paid_date', '2025-09-10',
      'amount', 1000,
      'payment_mode', 'cash'
    )),
    p_summaries => jsonb_build_array(jsonb_build_object(
      'rd_id', v_rd_facts,
      'facts_version', 1,
      'projected_on', '2026-12-05',
      'paid_through_no', 56,
      'deposited_through_no', 55,
      'open_items', '[]'::jsonb
    ))
  );
  SELECT is_stale INTO v_stale FROM public.rd_ledger_summary WHERE rd_id = v_rd_facts;
  ASSERT v_stale = FALSE, 'CASE 26b FAILED: fresh summary started as stale';

  PERFORM public.set_deposit_status(
    p_id => v_rd_facts,
    p_status => 'discontinued',
    p_discontinued_at => DATE '2026-12-05'
  );
  SELECT is_stale INTO v_stale FROM public.rd_ledger_summary WHERE rd_id = v_rd_facts;
  ASSERT v_stale = TRUE, 'CASE 26b FAILED: fact-bearing RD summary was not marked is_stale on status change';

  -- Rewriting summary via apply_rd_ledger_change clears is_stale back to false.
  PERFORM public.apply_rd_ledger_change(
    p_summaries => jsonb_build_array(jsonb_build_object(
      'rd_id', v_rd_facts,
      'facts_version', 1,
      'projected_on', '2026-12-05',
      'paid_through_no', 56,
      'deposited_through_no', 55,
      'open_items', '[]'::jsonb
    ))
  );
  SELECT is_stale INTO v_stale FROM public.rd_ledger_summary WHERE rd_id = v_rd_facts;
  ASSERT v_stale = FALSE, 'CASE 26b FAILED: apply_rd_ledger_change did not clear is_stale';

  PERFORM public.set_deposit_status(p_id => v_rd_facts, p_status => 'active');
  PERFORM public.apply_rd_ledger_change(
    p_summaries => jsonb_build_array(jsonb_build_object(
      'rd_id', v_rd_facts,
      'facts_version', 1,
      'projected_on', '2026-12-05',
      'paid_through_no', 56,
      'deposited_through_no', 55,
      'open_items', '[]'::jsonb
    ))
  );
  PERFORM public.save_deposit_extension(
    p_id => v_ext_rd,
    p_account_id => v_rd_facts,
    p_extension_no => 1,
    p_extended_from_date => DATE '2026-01-10',
    p_added_years => 5,
    p_added_months => 0,
    p_interest_rate => 6.70,
    p_rd_mode => 'withDeposits'
  );
  SELECT is_stale INTO v_stale FROM public.rd_ledger_summary WHERE rd_id = v_rd_facts;
  ASSERT v_stale = TRUE, 'CASE 26b FAILED: save_deposit_extension did not mark fact-bearing RD summary is_stale';

  -- 26c. BEFORE UPDATE trigger blocks financial-term edits on fact-bearing RD.
  v_caught := FALSE;
  BEGIN
    PERFORM public.save_recurring_deposit(
      p_id => v_rd_facts,
      p_customer_id => v_cust,
      p_status => 'active',
      p_scheme_type => 'recurringDeposit',
      p_account_no => '0200099927',
      p_installment_amount => 2000,
      p_interest_rate => 6.70,
      p_term_years => 5,
      p_term_months => 0,
      p_start_date => DATE '2021-01-10',
      p_initial_paid_installments => 55
    );
  EXCEPTION WHEN check_violation THEN
    v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 26c FAILED: financial-term edit on fact-bearing RD was not blocked';

  -- 26d. BEFORE UPDATE trigger blocks start_date edit on fact-free RD with extension.
  PERFORM public.save_deposit_extension(
    p_id => gen_random_uuid(),
    p_account_id => v_rd_free,
    p_extension_no => 1,
    p_extended_from_date => DATE '2030-01-10',
    p_added_years => 5,
    p_added_months => 0,
    p_interest_rate => 6.70,
    p_rd_mode => 'withoutDeposits'
  );
  v_caught := FALSE;
  BEGIN
    PERFORM public.save_recurring_deposit(
      p_id => v_rd_free,
      p_customer_id => v_cust,
      p_status => 'active',
      p_scheme_type => 'recurringDeposit',
      p_account_no => '0200099926',
      p_installment_amount => 1000,
      p_interest_rate => 6.70,
      p_term_years => 5,
      p_term_months => 0,
      p_start_date => DATE '2025-02-10',
      p_initial_paid_installments => 6
    );
  EXCEPTION WHEN check_violation THEN
    v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 26d FAILED: start_date edit on extended RD was not blocked';

  -- 26e. BEFORE UPDATE trigger blocks scheme_type/start_date/tenure edits on extended OTD.
  PERFORM public.save_one_time_deposit(
    p_id => v_otd_ext,
    p_customer_id => v_cust,
    p_status => 'active',
    p_scheme_type => 'timeDeposit',
    p_account_no => '0300099926',
    p_principal_amount => 50000,
    p_interest_rate => 7.50,
    p_term_years => 5,
    p_term_months => 0,
    p_start_date => DATE '2021-01-10'
  );
  PERFORM public.save_deposit_extension(
    p_id => v_ext_otd,
    p_account_id => v_otd_ext,
    p_extension_no => 1,
    p_extended_from_date => DATE '2026-01-10',
    p_added_years => 5,
    p_added_months => 0,
    p_interest_rate => 7.50
  );
  v_caught := FALSE;
  BEGIN
    PERFORM public.save_one_time_deposit(
      p_id => v_otd_ext,
      p_customer_id => v_cust,
      p_status => 'active',
      p_scheme_type => 'monthlyIncomeScheme',
      p_account_no => '0300099926',
      p_principal_amount => 50000,
      p_interest_rate => 7.50,
      p_term_years => 5,
      p_term_months => 0,
      p_start_date => DATE '2021-01-10'
    );
  EXCEPTION WHEN check_violation THEN
    v_caught := TRUE;
  END;
  ASSERT v_caught, 'CASE 26e FAILED: scheme_type edit on extended OTD was not blocked';

  -- Non-coupled edit (account_no) on extended OTD succeeds.
  PERFORM public.save_one_time_deposit(
    p_id => v_otd_ext,
    p_customer_id => v_cust,
    p_status => 'active',
    p_scheme_type => 'timeDeposit',
    p_account_no => '0300099929',
    p_principal_amount => 50000,
    p_interest_rate => 7.50,
    p_term_years => 5,
    p_term_months => 0,
    p_start_date => DATE '2021-01-10'
  );
END $$;
ROLLBACK;

\echo '== CASE 27: Deposit notes persist on RD & OTD, trim blanks to NULL, and stay editable when ledger-locked =='
BEGIN;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'owner', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_cust UUID := (SELECT id FROM public.customers WHERE agent_id = auth.uid() LIMIT 1);
  v_rd UUID := gen_random_uuid();
  v_otd UUID := gen_random_uuid();
  v_rd_note TEXT;
  v_otd_note TEXT;
  v_stale BOOLEAN;
BEGIN
  PERFORM public.save_recurring_deposit(
    p_id => v_rd,
    p_customer_id => v_cust,
    p_status => 'active',
    p_scheme_type => 'recurringDeposit',
    p_account_no => '0200099927',
    p_serial_no => '927',
    p_installment_amount => 1000,
    p_interest_rate => 6.70,
    p_term_years => 5,
    p_term_months => 0,
    p_start_date => DATE '2026-01-10',
    p_notes => '  Bakery MG Road  '
  );
  SELECT notes INTO v_rd_note FROM public.recurring_deposit_details_view WHERE id = v_rd;
  ASSERT v_rd_note = 'Bakery MG Road', 'CASE 27a FAILED: RD notes not trimmed/exposed in view';

  -- Record a ledger transaction + summary, then edit notes: must succeed and NOT mark summary stale.
  PERFORM public.apply_rd_ledger_change(
    p_upsert_transactions => jsonb_build_array(jsonb_build_object(
      'id', gen_random_uuid(), 'rd_id', v_rd, 'paid_date', '2026-02-10', 'amount', 1000, 'payment_mode', 'cash')),
    p_summaries => jsonb_build_array(jsonb_build_object(
      'rd_id', v_rd, 'facts_version', 1, 'projected_on', '2026-02-10', 'paid_through_no', 1))
  );
  PERFORM public.save_recurring_deposit(
    p_id => v_rd,
    p_customer_id => v_cust,
    p_status => 'active',
    p_scheme_type => 'recurringDeposit',
    p_account_no => '0200099927',
    p_serial_no => '927',
    p_installment_amount => 1000,
    p_interest_rate => 6.70,
    p_term_years => 5,
    p_term_months => 0,
    p_start_date => DATE '2026-01-10',
    p_notes => 'Daughter RD'
  );
  SELECT notes INTO v_rd_note FROM public.recurring_deposit_details_view WHERE id = v_rd;
  SELECT is_stale INTO v_stale FROM public.rd_ledger_summary WHERE rd_id = v_rd;
  ASSERT v_rd_note = 'Daughter RD' AND NOT v_stale,
    'CASE 27b FAILED: RD notes edit failed or wrongly invalidated summary';

  -- Whitespace-only note normalizes to NULL on OTD.
  PERFORM public.save_one_time_deposit(
    p_id => v_otd,
    p_customer_id => v_cust,
    p_status => 'active',
    p_scheme_type => 'timeDeposit',
    p_account_no => '0300099927',
    p_principal_amount => 25000,
    p_interest_rate => 7.50,
    p_term_years => 5,
    p_term_months => 0,
    p_start_date => DATE '2026-01-10',
    p_notes => 'Shop FD'
  );
  SELECT notes INTO v_otd_note FROM public.one_time_deposit_details_view WHERE id = v_otd;
  ASSERT v_otd_note = 'Shop FD', 'CASE 27c FAILED: OTD notes not exposed in view';

  PERFORM public.save_one_time_deposit(
    p_id => v_otd,
    p_customer_id => v_cust,
    p_status => 'active',
    p_scheme_type => 'timeDeposit',
    p_account_no => '0300099927',
    p_principal_amount => 25000,
    p_interest_rate => 7.50,
    p_term_years => 5,
    p_term_months => 0,
    p_start_date => DATE '2026-01-10',
    p_notes => '   '
  );
  SELECT notes INTO v_otd_note FROM public.one_time_deposit_details_view WHERE id = v_otd;
  ASSERT v_otd_note IS NULL, 'CASE 27d FAILED: blank OTD notes did not normalize to NULL';
END $$;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- CASE 28: pg_cron log pruning & Supabase Advisor hardening
-- ---------------------------------------------------------------------------
BEGIN;
DO $$
DECLARE
  v_old_id UUID := gen_random_uuid();
  v_new_id UUID := gen_random_uuid();
  v_deleted BIGINT;
  v_job_schedule TEXT;
  v_is_admin_vol CHAR;
  v_bare_rls_count INT;
BEGIN
  -- 28a: prune_app_error_logs deletes rows older than 60 days and keeps recent rows.
  INSERT INTO public.app_error_logs (id, platform, error_message, created_at)
  VALUES
    (v_old_id, 'android', 'stale log', now() - INTERVAL '61 days'),
    (v_new_id, 'android', 'fresh log', now() - INTERVAL '5 days');

  v_deleted := private.prune_app_error_logs();
  ASSERT v_deleted >= 1
    AND NOT EXISTS (SELECT 1 FROM public.app_error_logs WHERE id = v_old_id)
    AND EXISTS (SELECT 1 FROM public.app_error_logs WHERE id = v_new_id),
    'CASE 28a FAILED: prune_app_error_logs did not prune >60d rows cleanly';

  -- 28b: Weekly cron job is scheduled.
  SELECT schedule INTO v_job_schedule
  FROM cron.job
  WHERE jobname = 'prune-app-error-logs-weekly';
  ASSERT v_job_schedule = '0 3 * * 0',
    'CASE 28b FAILED: prune-app-error-logs-weekly cron job missing or wrong schedule';

  -- 28c: Advisor invariants (STABLE is_admin, FK indexes present, duplicate dropped, InitPlan RLS).
  SELECT provolatile INTO v_is_admin_vol
  FROM pg_proc
  WHERE oid = 'public.is_admin()'::regprocedure;
  ASSERT v_is_admin_vol = 's', 'CASE 28c FAILED: public.is_admin() is not STABLE';

  ASSERT EXISTS (
    SELECT 1 FROM pg_indexes
    WHERE schemaname = 'public' AND indexname = 'idx_app_error_logs_agent_id'
  ), 'CASE 28c FAILED: idx_app_error_logs_agent_id missing';

  ASSERT EXISTS (
    SELECT 1 FROM pg_indexes
    WHERE schemaname = 'public' AND indexname = 'idx_admin_audit_logs_admin_id'
  ), 'CASE 28c FAILED: idx_admin_audit_logs_admin_id missing';

  ASSERT NOT EXISTS (
    SELECT 1 FROM pg_indexes
    WHERE schemaname = 'public' AND indexname = 'idx_user_roles_user_id'
  ), 'CASE 28c FAILED: duplicate idx_user_roles_user_id still exists';

  SELECT COUNT(*) INTO v_bare_rls_count
  FROM pg_policies
  WHERE schemaname = 'public'
    AND (
      roles::text[] <> ARRAY['authenticated']
      OR COALESCE(qual, '') ~ '\bauth\.uid\(\)' AND COALESCE(qual, '') !~ '\(SELECT auth\.uid\(\)'
      OR COALESCE(with_check, '') ~ '\bauth\.uid\(\)' AND COALESCE(with_check, '') !~ '\(SELECT auth\.uid\(\)'
    );
  ASSERT v_bare_rls_count = 0,
    format('CASE 28c FAILED: %s public RLS policies missing authenticated scope or InitPlan', v_bare_rls_count);

  -- 28d: private.can_access_agent rejects invalid p_mode.
  ASSERT NOT private.can_access_agent(gen_random_uuid(), 'delete'),
    'CASE 28d FAILED: invalid p_mode was not rejected';
END $$;
ROLLBACK;

\echo '== CASE 29: cash_in_hand_bank & cash_in_hand_cheque persist via apply_rd_ledger_change and default to 0 when omitted'
BEGIN;
SELECT set_config('test.target_rd', :'rd_id', true) \gset junk
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'owner', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_rd_id UUID := current_setting('test.target_rd')::uuid;
  v_bank NUMERIC;
  v_cheque NUMERIC;
BEGIN
  PERFORM public.apply_rd_ledger_change(
    p_summaries := jsonb_build_array(
      jsonb_build_object(
        'rd_id', v_rd_id,
        'facts_version', 1,
        'projected_on', '2026-12-14',
        'paid_through_no', 1,
        'deposited_through_no', 0,
        'cash_in_hand_cash', 0,
        'cash_in_hand_digital', 0,
        'cash_in_hand_bank', 1500,
        'cash_in_hand_cheque', 2500
      )
    )
  );
  SELECT cash_in_hand_bank, cash_in_hand_cheque INTO v_bank, v_cheque
  FROM public.rd_ledger_summary
  WHERE rd_id = v_rd_id;
  ASSERT v_bank = 1500 AND v_cheque = 2500,
    format('CASE 29a FAILED: expected bank=1500, cheque=2500, got bank=%s, cheque=%s', v_bank, v_cheque);

  -- Omitting cash_in_hand_bank & cash_in_hand_cheque defaults cleanly to 0 for older clients.
  PERFORM public.apply_rd_ledger_change(
    p_summaries := jsonb_build_array(
      jsonb_build_object(
        'rd_id', v_rd_id,
        'facts_version', 2,
        'projected_on', '2026-12-14',
        'paid_through_no', 1,
        'deposited_through_no', 0,
        'cash_in_hand_cash', 1000,
        'cash_in_hand_digital', 500
      )
    )
  );
  SELECT cash_in_hand_bank, cash_in_hand_cheque INTO v_bank, v_cheque
  FROM public.rd_ledger_summary
  WHERE rd_id = v_rd_id;
  ASSERT v_bank = 0 AND v_cheque = 0,
    format('CASE 29b FAILED: expected default bank=0, cheque=0, got bank=%s, cheque=%s', v_bank, v_cheque);
END $$;
ROLLBACK;

\echo '== CASE 30: agent_cash_transfers RLS + constraints, rd_po_deposits.payment_mode, and custody_delta_*'
BEGIN;
SELECT set_config('test.owner', :'owner', true) \gset junk
SELECT set_config('test.target_rd', :'rd_id', true) \gset junk
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'owner', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_owner UUID := current_setting('test.owner')::uuid;
  v_rd_id UUID := current_setting('test.target_rd')::uuid;
  v_tx_id UUID := gen_random_uuid();
  v_po_id UUID := gen_random_uuid();
  v_mode TEXT;
  v_dc NUMERIC;
  v_db NUMERIC;
  v_dq NUMERIC;
  v_failed BOOLEAN := false;
BEGIN
  -- 30a: Valid bank -> cash transfer succeeds for owner
  INSERT INTO public.agent_cash_transfers (id, agent_id, from_bucket, to_bucket, amount, transferred_on, notes)
  VALUES (v_tx_id, v_owner, 'bank', 'cash', 5000, '2026-12-21', 'ATM');

  -- 30b: Distinct-bucket CHECK rejects cash -> cash
  BEGIN
    INSERT INTO public.agent_cash_transfers (agent_id, from_bucket, to_bucket, amount, transferred_on)
    VALUES (v_owner, 'cash', 'cash', 1000, '2026-12-21');
  EXCEPTION WHEN check_violation THEN
    v_failed := true;
  END;
  ASSERT v_failed, 'CASE 30b FAILED: same-bucket transfer was not rejected';

  -- 30c: Positive amount CHECK rejects 0
  v_failed := false;
  BEGIN
    INSERT INTO public.agent_cash_transfers (agent_id, from_bucket, to_bucket, amount, transferred_on)
    VALUES (v_owner, 'bank', 'cash', 0, '2026-12-21');
  EXCEPTION WHEN check_violation THEN
    v_failed := true;
  END;
  ASSERT v_failed, 'CASE 30c FAILED: zero-amount transfer was not rejected';

  -- 30e: apply_rd_ledger_change persists rd_po_deposits.payment_mode and custody_delta_*
  PERFORM public.apply_rd_ledger_change(
    p_insert_po_deposits := jsonb_build_array(
      jsonb_build_object(
        'id', v_po_id,
        'rd_id', v_rd_id,
        'deposited_on', '2026-12-21',
        'installment_count', 1,
        'fee_paid', 0,
        'amount', 1000,
        'payment_mode', 'cash'
      )
    ),
    p_summaries := jsonb_build_array(
      jsonb_build_object(
        'rd_id', v_rd_id,
        'facts_version', 3,
        'projected_on', '2026-12-21',
        'paid_through_no', 1,
        'deposited_through_no', 1,
        'custody_delta_cash', -1000,
        'custody_delta_bank', 1000,
        'custody_delta_cheque', 0
      )
    )
  );
  SELECT payment_mode INTO v_mode FROM public.rd_po_deposits WHERE id = v_po_id;
  SELECT custody_delta_cash, custody_delta_bank, custody_delta_cheque
    INTO v_dc, v_db, v_dq
  FROM public.rd_ledger_summary WHERE rd_id = v_rd_id;
  ASSERT v_mode = 'cash' AND v_dc = -1000 AND v_db = 1000 AND v_dq = 0,
    format('CASE 30e FAILED: mode=%s dc=%s db=%s dq=%s', v_mode, v_dc, v_db, v_dq);

  -- 30f: trigger_agent_cash_transfers_updated_at is attached to public.agent_cash_transfers
  ASSERT EXISTS (
    SELECT 1
    FROM pg_trigger tg
    JOIN pg_class c ON c.oid = tg.tgrelid
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
      AND c.relname = 'agent_cash_transfers'
      AND tg.tgname = 'trigger_agent_cash_transfers_updated_at'
      AND NOT tg.tgisinternal
  ), 'CASE 30f FAILED: missing updated_at trigger on public.agent_cash_transfers';
END $$;

-- 30d: Non-admin agent cannot read or write another agent's cash transfers (RLS)
SELECT set_config('request.jwt.claims', json_build_object('sub', :'other', 'role', 'authenticated')::text, true) \gset junk
DO $$
DECLARE
  v_owner UUID := current_setting('test.owner')::uuid;
  v_visible INT;
  v_failed BOOLEAN := false;
BEGIN
  SELECT count(*) INTO v_visible
  FROM public.agent_cash_transfers
  WHERE agent_id = v_owner;
  ASSERT v_visible = 0, 'CASE 30d FAILED: non-admin could read another agent cash transfers';

  BEGIN
    INSERT INTO public.agent_cash_transfers (agent_id, from_bucket, to_bucket, amount, transferred_on)
    VALUES (v_owner, 'bank', 'cash', 500, '2026-12-21');
  EXCEPTION WHEN insufficient_privilege THEN
    v_failed := true;
  END;
  ASSERT v_failed, 'CASE 30d FAILED: cross-agent transfer insert was not blocked by RLS';
END $$;
ROLLBACK;

\echo '== ALL 30 SQL CONTRACT ASSERTIONS PASSED =='
