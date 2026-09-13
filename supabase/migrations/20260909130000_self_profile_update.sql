-- =============================================================================
-- DDSE Migration: Let users update their own contact details
--
-- No RLS policy ever allowed a user to update their own user_profiles row —
-- only the admin-scoped policy exists. This is why the Settings page's
-- Profile section had no real edit capability. Adding a blanket "self can
-- update own row" policy would itself be a privilege-escalation hole (any
-- authenticated user could set their own role_code to 'super_admin' via a
-- direct API call, bypassing the UI). So this pairs a self-update policy
-- with a trigger that silently reverts any attempted change to a
-- privileged column back to its prior value for non-admin self-updates —
-- only email/phone_number/mfa_enrolled are actually settable this way.
-- =============================================================================

CREATE POLICY user_profiles_self_update_contact ON public.user_profiles
  FOR UPDATE USING (auth.uid() = id);

CREATE OR REPLACE FUNCTION public.restrict_self_profile_update()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  IF auth.uid() = NEW.id AND NOT (
    EXISTS (SELECT 1 FROM public.user_profiles up WHERE up.id = auth.uid() AND up.is_platform_owner = true)
    OR public.my_role_code() = 'super_admin'
  ) THEN
    NEW.role_code             := OLD.role_code;
    NEW.directorate_code      := OLD.directorate_code;
    NEW.status                := OLD.status;
    NEW.is_platform_owner     := OLD.is_platform_owner;
    NEW.service_number        := OLD.service_number;
    NEW.full_name             := OLD.full_name;
    NEW.rank_code              := OLD.rank_code;
    NEW.flagged                := OLD.flagged;
    NEW.flagged_reason         := OLD.flagged_reason;
    NEW.flagged_at             := OLD.flagged_at;
    NEW.flagged_by             := OLD.flagged_by;
    NEW.must_change_password  := OLD.must_change_password;
    NEW.mfa_required           := OLD.mfa_required;
    -- email, phone_number, mfa_enrolled, updated_at may change.
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_restrict_self_profile_update ON public.user_profiles;
CREATE TRIGGER trg_restrict_self_profile_update
  BEFORE UPDATE ON public.user_profiles
  FOR EACH ROW EXECUTE FUNCTION public.restrict_self_profile_update();
