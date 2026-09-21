-- =============================================================================
-- DDSE Migration: Security Fixes - Privilege Escalation Prevention
--
-- This migration addresses critical security vulnerabilities identified in
-- Phase 1 of the improvement plan:
--
-- 1. Enhance the handle_new_user() trigger to prevent ALL privileged roles
--    from being self-assigned during registration, not just a subset
-- 2. Add additional security constraints to prevent role escalation through
--    direct database manipulation
-- 3. Ensure pending/suspended accounts cannot bypass authorization checks
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 1. Update handle_new_user() trigger to block ALL privileged roles
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_role text;
BEGIN
  -- SECURITY FIX: Block ALL privileged roles from self-assignment
  -- Based on RBAC privileged flag in role definitions
  v_role := coalesce(new.raw_user_meta_data->>'roleCode', 'staff');

  -- Privileged roles that cannot be self-assigned during registration
  IF v_role IN (
    'platform_owner', 'super_admin', 'director', 'commander', 'admin',
    'engineering_officer', 'safety_officer', 'armoury_officer',
    'logistics_officer', 'inspection_officer', 'auditor'
  ) THEN
    v_role := 'staff';
  END IF;

  -- Always force status to pending for public registrations
  -- Admin-created accounts bypass this trigger entirely
  INSERT INTO public.user_profiles (
    id, full_name, email, service_number,
    phone_number, rank_code, role_code, directorate_code,
    status, mfa_required, mfa_enrolled, must_change_password, is_platform_owner
  ) VALUES (
    new.id,
    coalesce(new.raw_user_meta_data->>'fullName',        'Unknown'),
    coalesce(new.raw_user_meta_data->>'email',           ''),
    coalesce(new.raw_user_meta_data->>'serviceNumber',   ''),
    coalesce(new.raw_user_meta_data->>'phoneNumber',     ''),
    coalesce(new.raw_user_meta_data->>'rankCode',        ''),
    v_role,                                                   -- validated above
    coalesce(new.raw_user_meta_data->>'directorateCode', ''),
    'pending',                                               -- force pending status
    false, false, false, false                               -- security defaults
  )
  ON CONFLICT (id) DO NOTHING;

  RETURN new;
END;
$$;

-- ---------------------------------------------------------------------------
-- 2. Add security constraint to prevent status bypass
-- ---------------------------------------------------------------------------

-- Ensure only admins can transition accounts out of pending status
DROP POLICY IF EXISTS user_profiles_status_update ON public.user_profiles;

CREATE POLICY user_profiles_status_update ON public.user_profiles
  FOR UPDATE
  TO authenticated
  USING (
    -- Allow users to update their own non-status fields
    (id = auth.uid() AND old.status = new.status)
    -- Allow admins to update status
    OR EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
      AND (up.is_platform_owner = true OR up.role_code IN ('platform_owner', 'super_admin', 'admin'))
    )
  )
  WITH CHECK (
    -- Same conditions for UPDATE as USING
    (id = auth.uid() AND old.status = new.status)
    OR EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
      AND (up.is_platform_owner = true OR up.role_code IN ('platform_owner', 'super_admin', 'admin'))
    )
  );

-- ---------------------------------------------------------------------------
-- 3. Add constraint to prevent direct role escalation
-- ---------------------------------------------------------------------------

-- Ensure role_code can only be changed by admins
DROP POLICY IF EXISTS user_profiles_role_update ON public.user_profiles;

CREATE POLICY user_profiles_role_update ON public.user_profiles
  FOR UPDATE
  TO authenticated
  USING (
    -- Allow users to update their own non-role fields
    (id = auth.uid() AND old.role_code = new.role_code)
    -- Allow admins to update role_code
    OR EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
      AND (up.is_platform_owner = true OR up.role_code IN ('platform_owner', 'super_admin', 'admin'))
    )
  )
  WITH CHECK (
    -- Same conditions for UPDATE as USING
    (id = auth.uid() AND old.role_code = new.role_code)
    OR EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
      AND (up.is_platform_owner = true OR up.role_code IN ('platform_owner', 'super_admin', 'admin'))
    )
  );

-- ---------------------------------------------------------------------------
-- 4. Add audit logging for role and status changes
-- ---------------------------------------------------------------------------

-- Create trigger function to audit role/status changes
CREATE OR REPLACE FUNCTION public.audit_role_status_changes()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF OLD.role_code != NEW.role_code OR OLD.status != NEW.status THEN
    INSERT INTO public.audit_logs (
      action,
      actor_id,
      entity_type,
      entity_id,
      metadata,
      created_at
    ) VALUES (
      'personnel.role_status_change',
      auth.uid(),
      'user_profile',
      NEW.id,
      jsonb_build_object(
        'old_role_code', OLD.role_code,
        'new_role_code', NEW.role_code,
        'old_status', OLD.status,
        'new_status', NEW.status
      ),
      now()
    );
  END IF;
  RETURN NEW;
END;
$$;

-- Drop existing trigger if exists
DROP TRIGGER IF EXISTS trg_audit_role_status_changes ON public.user_profiles;

-- Create the trigger
CREATE TRIGGER trg_audit_role_status_changes
  AFTER UPDATE OF role_code, status ON public.user_profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.audit_role_status_changes();

COMMENT ON FUNCTION public.handle_new_user() IS
  'Security-enhanced trigger that prevents ALL privileged roles from being self-assigned during registration. Forces pending status for all public registrations.';

COMMENT ON FUNCTION public.audit_role_status_changes() IS
  'Audit trigger that logs all role_code and status changes to user_profiles for security monitoring.';
