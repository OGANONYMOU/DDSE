
-- >>>>>>>>>> repair hardening (not in supabase/migrations)
CREATE OR REPLACE FUNCTION public.is_active_user() RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT EXISTS (SELECT 1 FROM public.user_profiles WHERE id = auth.uid() AND status = 'active');
$$;

-- Pending or suspended accounts hold no role. Returns '' rather than NULL so that
-- NOT (... OR my_role_code() = 'super_admin') in guard triggers stays true/false.
CREATE OR REPLACE FUNCTION public.my_role_code() RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT coalesce((SELECT role_code FROM public.user_profiles
                   WHERE id = auth.uid() AND status = 'active'), '');
$$;

CREATE OR REPLACE FUNCTION public.is_admin_or_above() RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT public.is_active_user() AND (
    EXISTS (SELECT 1 FROM public.user_profiles WHERE id = auth.uid() AND is_platform_owner = true)
    OR public.my_role_code() IN ('super_admin','director','commander','admin','auditor')
  );
$$;

-- Only an active platform owner or super admin may decide registrations, never their own.
ALTER FUNCTION public.process_registration_decision(uuid, text, text) RENAME TO process_registration_decision_unchecked;
REVOKE EXECUTE ON FUNCTION public.process_registration_decision_unchecked(uuid, text, text) FROM PUBLIC, anon, authenticated;

CREATE FUNCTION public.process_registration_decision(p_approval_id uuid, p_decision text, p_notes text DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NOT public.is_active_user() OR NOT (
    EXISTS (SELECT 1 FROM public.user_profiles WHERE id = auth.uid() AND is_platform_owner = true)
    OR public.my_role_code() IN ('platform_owner','super_admin')
  ) THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;
  IF EXISTS (SELECT 1 FROM public.registration_approvals WHERE id = p_approval_id AND user_id = auth.uid()) THEN
    RAISE EXCEPTION 'cannot decide your own registration' USING ERRCODE = '42501';
  END IF;
  RETURN public.process_registration_decision_unchecked(p_approval_id, p_decision, p_notes);
END;
$$;
REVOKE EXECUTE ON FUNCTION public.process_registration_decision(uuid, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.process_registration_decision(uuid, text, text) TO authenticated;

-- Evidence and project files: active accounts only.
ALTER POLICY evidence_storage_read ON storage.objects USING (bucket_id = 'evidence' AND public.is_active_user());
ALTER POLICY evidence_storage_insert ON storage.objects WITH CHECK (bucket_id = 'evidence' AND public.is_active_user());
ALTER POLICY project_documents_storage_read ON storage.objects USING (bucket_id = 'project-documents' AND public.is_active_user());
ALTER POLICY project_documents_storage_insert ON storage.objects WITH CHECK (bucket_id = 'project-documents' AND public.is_active_user());
