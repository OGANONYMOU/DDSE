-- =============================================================================
-- DDSE Migration: Restore the superadmin auto-bootstrap trigger
--
-- 20260518200000_superadmin_bootstrap.sql installed a handle_new_user()
-- trigger that auto-promotes signups matching public.superadmin_emails to
-- role_code='platform_owner', is_platform_owner=true, status='active'.
-- 20260831120000_personnel_admin_actions.sql later did
-- CREATE OR REPLACE FUNCTION public.handle_new_user() to add rank_code/
-- email/phone_number to the insert, which — being a full replace, not a
-- patch — silently dropped the is_superadmin_email() check along with
-- is_platform_owner/mfa_required/mfa_enrolled. Since migrations apply in
-- order, that later, incomplete version is what's been live since. This
-- restores the bootstrap check, combined with the newer fields, in a single
-- final definition so nothing gets dropped again by an unrelated future edit.
-- =============================================================================

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_is_superadmin boolean;
  v_service_number text;
BEGIN
  v_is_superadmin := public.is_superadmin_email(NEW.email);

  v_service_number := COALESCE(
    NULLIF(NEW.raw_user_meta_data->>'serviceNumber', ''),
    split_part(NEW.email, '@', 1)
  );

  INSERT INTO public.user_profiles (
    id,
    full_name,
    service_number,
    role_code,
    directorate_code,
    status,
    must_change_password,
    rank_code,
    email,
    phone_number,
    is_platform_owner,
    mfa_required,
    mfa_enrolled
  )
  VALUES (
    NEW.id,
    COALESCE(
      NULLIF(NEW.raw_user_meta_data->>'fullName', ''),
      NULLIF(NEW.raw_user_meta_data->>'full_name', ''),
      'New User'
    ),
    v_service_number,
    CASE WHEN v_is_superadmin THEN 'platform_owner'
      ELSE COALESCE(NULLIF(NEW.raw_user_meta_data->>'roleCode', ''), 'base_soldier')
    END,
    CASE WHEN v_is_superadmin THEN 'admin'
      ELSE COALESCE(NULLIF(NEW.raw_user_meta_data->>'directorateCode', ''), 'unassigned')
    END,
    CASE WHEN v_is_superadmin THEN 'active' ELSE 'pending' END,
    false,
    NEW.raw_user_meta_data->>'rankCode',
    COALESCE(NULLIF(NEW.raw_user_meta_data->>'email', ''), NEW.email),
    NEW.raw_user_meta_data->>'phoneNumber',
    v_is_superadmin,
    false,
    false
  )
  ON CONFLICT (id) DO UPDATE SET
    role_code          = CASE WHEN v_is_superadmin THEN 'platform_owner' ELSE user_profiles.role_code END,
    directorate_code   = CASE WHEN v_is_superadmin THEN 'admin'          ELSE user_profiles.directorate_code END,
    status              = CASE WHEN v_is_superadmin THEN 'active'         ELSE user_profiles.status END,
    is_platform_owner  = v_is_superadmin OR user_profiles.is_platform_owner,
    updated_at         = now();

  RETURN NEW;
END;
$$;
