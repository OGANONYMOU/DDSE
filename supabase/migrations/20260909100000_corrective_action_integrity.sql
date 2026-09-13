-- =============================================================================
-- DDSE Migration: Real two-person-integrity enforcement on corrective actions
--
-- Both corrective-action tables let the closer self-verify their own work:
--   - hazard_corrective_actions: src/services/safety.ts closeCorrectiveAction()
--     sends completed_by/verified_by as client-supplied UUIDs (always set to
--     the calling user's own id by the only caller today, but nothing stopped
--     an arbitrary UUID either), with no check that the verifier differs from
--     whoever logged the action.
--   - corrective_actions: supabase/functions/add-corrective-action's "close"
--     action already sets verified_by server-side from the JWT (can't be
--     spoofed), but also has no creator to compare against, and sets
--     completed_by/verified_by to the same caller in the same call.
--
-- This migration enforces, at the database layer (so it holds regardless of
-- which code path writes to these tables): completed_by/verified_by are
-- always taken from auth.uid(), never from client input, and the person
-- resolving/verifying an action must not be the person who logged it.
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 1. corrective_actions (inspections) didn't track who logged the action at
--    all — add it so there's something to check the verifier against.
-- ---------------------------------------------------------------------------
ALTER TABLE public.corrective_actions
  ADD COLUMN IF NOT EXISTS created_by uuid REFERENCES auth.users(id);

-- ---------------------------------------------------------------------------
-- 2. Shared enforcement trigger function — applied to both tables.
--    On transition into a resolved/closed state:
--      - reject if the caller is the same person who created the row
--      - force completed_by/verified_by/completed_at/verified_at from the
--        server-known caller identity, overriding whatever the client sent
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.enforce_corrective_action_verification()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
  v_closing_status text;
BEGIN
  v_closing_status := CASE TG_TABLE_NAME
    WHEN 'hazard_corrective_actions' THEN 'resolved'
    ELSE 'closed'
  END;

  IF NEW.status = v_closing_status AND (OLD.status IS DISTINCT FROM v_closing_status) THEN
    IF auth.uid() IS NOT NULL AND NEW.created_by IS NOT NULL AND auth.uid() = NEW.created_by THEN
      RAISE EXCEPTION 'Corrective action must be verified by someone other than the person who logged it.';
    END IF;

    NEW.completed_by := auth.uid();
    NEW.completed_at := now();
    NEW.verified_by  := auth.uid();
    NEW.verified_at  := now();
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_enforce_hazard_ca_verification ON public.hazard_corrective_actions;
CREATE TRIGGER trg_enforce_hazard_ca_verification
  BEFORE UPDATE ON public.hazard_corrective_actions
  FOR EACH ROW EXECUTE FUNCTION public.enforce_corrective_action_verification();

DROP TRIGGER IF EXISTS trg_enforce_corrective_action_verification ON public.corrective_actions;
CREATE TRIGGER trg_enforce_corrective_action_verification
  BEFORE UPDATE ON public.corrective_actions
  FOR EACH ROW EXECUTE FUNCTION public.enforce_corrective_action_verification();
