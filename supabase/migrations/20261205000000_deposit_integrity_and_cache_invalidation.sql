-- ==========================================================================================
-- Deposit Structural Integrity Guards & Atomic RD Ledger Summary Cache Invalidation
-- ==========================================================================================
-- 1. Adds `is_stale` to `public.rd_ledger_summary` so fact-bearing RD summaries can be
--    invalidated atomically without flashing fake pristine arrears.
-- 2. Adds table-level `BEFORE UPDATE` integrity triggers on `recurring_deposits` and
--    `one_time_deposits` so structural locks survive future RPC signature changes:
--      - RD financial terms locked once any ledger fact exists (transactions, PO deposits,
--        or fee absorptions).
--      - RD & OTD base schedule terms locked while `deposit_extensions` rows exist.
-- 3. Adds `AFTER UPDATE` / `AFTER INSERT OR UPDATE OR DELETE` cache-invalidation triggers
--    on `recurring_deposits` and `deposit_extensions`:
--      - Fact-free RD -> deletes `rd_ledger_summary` (exact immediately via pristine fallback).
--      - Fact-bearing RD -> marks `rd_ledger_summary.is_stale = true` (auto-rebuilt by Hub).
-- ==========================================================================================

-- ------------------------------------------------------------------------------------------
-- 1. `rd_ledger_summary.is_stale` + auto-clear on summary rewrite
-- ------------------------------------------------------------------------------------------
ALTER TABLE public.rd_ledger_summary
  ADD COLUMN IF NOT EXISTS is_stale BOOLEAN NOT NULL DEFAULT false;

CREATE OR REPLACE FUNCTION private.clear_rd_summary_stale_on_rewrite()
RETURNS TRIGGER AS $$
BEGIN
  -- When a summary row is rewritten without explicitly flipping `is_stale` from false -> true
  -- (e.g. `apply_rd_ledger_change` upserting a freshly projected summary), clear `is_stale`.
  IF OLD.is_stale AND NEW.is_stale THEN
    NEW.is_stale := false;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private;

DROP TRIGGER IF EXISTS trg_rd_ledger_summary_clear_stale ON public.rd_ledger_summary;
CREATE TRIGGER trg_rd_ledger_summary_clear_stale
  BEFORE UPDATE ON public.rd_ledger_summary
  FOR EACH ROW
  EXECUTE FUNCTION private.clear_rd_summary_stale_on_rewrite();

-- ------------------------------------------------------------------------------------------
-- 2. Atomic `rd_ledger_summary` cache invalidation helper & triggers
-- ------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.invalidate_rd_ledger_summary(p_rd_id UUID)
RETURNS VOID AS $$
BEGIN
  IF EXISTS (SELECT 1 FROM public.rd_transactions WHERE rd_id = p_rd_id)
     OR EXISTS (SELECT 1 FROM public.rd_po_deposits WHERE rd_id = p_rd_id)
     OR EXISTS (SELECT 1 FROM public.rd_fee_absorptions WHERE rd_id = p_rd_id)
  THEN
    UPDATE public.rd_ledger_summary
    SET is_stale = true, updated_at = NOW()
    WHERE rd_id = p_rd_id AND NOT is_stale;
  ELSE
    DELETE FROM public.rd_ledger_summary WHERE rd_id = p_rd_id;
  END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private;

CREATE OR REPLACE FUNCTION private.on_recurring_deposit_invalidate_summary()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.installment_amount IS DISTINCT FROM OLD.installment_amount
     OR NEW.start_date IS DISTINCT FROM OLD.start_date
     OR NEW.term_years IS DISTINCT FROM OLD.term_years
     OR NEW.term_months IS DISTINCT FROM OLD.term_months
     OR NEW.initial_paid_installments IS DISTINCT FROM OLD.initial_paid_installments
     OR NEW.opening_receivable IS DISTINCT FROM OLD.opening_receivable
     OR NEW.status IS DISTINCT FROM OLD.status
     OR NEW.discontinued_at IS DISTINCT FROM OLD.discontinued_at
     OR NEW.closed_at IS DISTINCT FROM OLD.closed_at
  THEN
    PERFORM private.invalidate_rd_ledger_summary(NEW.id);
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private;

DROP TRIGGER IF EXISTS trg_recurring_deposits_invalidate_summary ON public.recurring_deposits;
CREATE TRIGGER trg_recurring_deposits_invalidate_summary
  AFTER UPDATE ON public.recurring_deposits
  FOR EACH ROW
  EXECUTE FUNCTION private.on_recurring_deposit_invalidate_summary();

CREATE OR REPLACE FUNCTION private.on_deposit_extension_invalidate_summary()
RETURNS TRIGGER AS $$
BEGIN
  PERFORM private.invalidate_rd_ledger_summary(COALESCE(NEW.account_id, OLD.account_id));
  RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private;

DROP TRIGGER IF EXISTS trg_deposit_extensions_invalidate_summary ON public.deposit_extensions;
CREATE TRIGGER trg_deposit_extensions_invalidate_summary
  AFTER INSERT OR UPDATE OR DELETE ON public.deposit_extensions
  FOR EACH ROW
  EXECUTE FUNCTION private.on_deposit_extension_invalidate_summary();

-- ------------------------------------------------------------------------------------------
-- 3. Structural `BEFORE UPDATE` integrity triggers on `recurring_deposits` & `one_time_deposits`
-- ------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.guard_recurring_deposit_update()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.installment_amount IS DISTINCT FROM OLD.installment_amount
     OR NEW.start_date IS DISTINCT FROM OLD.start_date
     OR NEW.term_years IS DISTINCT FROM OLD.term_years
     OR NEW.term_months IS DISTINCT FROM OLD.term_months
     OR NEW.initial_paid_installments IS DISTINCT FROM OLD.initial_paid_installments
     OR NEW.opening_receivable IS DISTINCT FROM OLD.opening_receivable
  THEN
    IF EXISTS (SELECT 1 FROM public.rd_transactions WHERE rd_id = NEW.id)
       OR EXISTS (SELECT 1 FROM public.rd_po_deposits WHERE rd_id = NEW.id)
       OR EXISTS (SELECT 1 FROM public.rd_fee_absorptions WHERE rd_id = NEW.id)
    THEN
      RAISE EXCEPTION 'Financial terms cannot be modified after ledger activity has been recorded.'
        USING ERRCODE = 'check_violation';
    END IF;
  END IF;

  IF NEW.start_date IS DISTINCT FROM OLD.start_date
     OR NEW.term_years IS DISTINCT FROM OLD.term_years
     OR NEW.term_months IS DISTINCT FROM OLD.term_months
  THEN
    IF EXISTS (SELECT 1 FROM public.deposit_extensions WHERE account_id = NEW.id) THEN
      RAISE EXCEPTION 'Base start date and tenure cannot be modified while deposit extensions exist.'
        USING ERRCODE = 'check_violation';
    END IF;
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private;

DROP TRIGGER IF EXISTS trg_recurring_deposits_guard_update ON public.recurring_deposits;
CREATE TRIGGER trg_recurring_deposits_guard_update
  BEFORE UPDATE ON public.recurring_deposits
  FOR EACH ROW
  EXECUTE FUNCTION private.guard_recurring_deposit_update();

CREATE OR REPLACE FUNCTION private.guard_one_time_deposit_update()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.scheme_type IS DISTINCT FROM OLD.scheme_type
     OR NEW.start_date IS DISTINCT FROM OLD.start_date
     OR NEW.term_years IS DISTINCT FROM OLD.term_years
     OR NEW.term_months IS DISTINCT FROM OLD.term_months
  THEN
    IF EXISTS (SELECT 1 FROM public.deposit_extensions WHERE account_id = NEW.id) THEN
      RAISE EXCEPTION 'Scheme type, start date, and tenure cannot be modified while deposit extensions exist.'
        USING ERRCODE = 'check_violation';
    END IF;
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private;

DROP TRIGGER IF EXISTS trg_one_time_deposits_guard_update ON public.one_time_deposits;
CREATE TRIGGER trg_one_time_deposits_guard_update
  BEFORE UPDATE ON public.one_time_deposits
  FOR EACH ROW
  EXECUTE FUNCTION private.guard_one_time_deposit_update();

NOTIFY pgrst, 'reload schema';
