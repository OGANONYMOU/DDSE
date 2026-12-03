-- Pending and suspended accounts must not reach data through directorate or
-- ownership rules, and file reads must follow the access rules of their record.

CREATE OR REPLACE FUNCTION public.my_directorate() RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT directorate_code FROM public.user_profiles WHERE id = auth.uid() AND status = 'active';
$$;

-- A restrictive policy is ANDed with every existing policy. user_profiles and
-- registration_approvals stay reachable so people can register and see their status.
DO $$
DECLARE t text;
BEGIN
  FOR t IN SELECT tablename FROM pg_tables WHERE schemaname = 'public'
           AND tablename NOT IN ('user_profiles', 'registration_approvals')
  LOOP
    EXECUTE format('DROP POLICY IF EXISTS require_active_account ON public.%I', t);
    EXECUTE format('CREATE POLICY require_active_account ON public.%I AS RESTRICTIVE
      FOR ALL TO authenticated USING (public.is_active_user()) WITH CHECK (public.is_active_user())', t);
  END LOOP;
END $$;

-- The subqueries run under the caller's RLS on evidence / project_documents.
ALTER POLICY evidence_storage_read ON storage.objects USING (
  bucket_id = 'evidence' AND public.is_active_user()
  AND EXISTS (SELECT 1 FROM public.evidence e WHERE e.storage_path = storage.objects.name));
ALTER POLICY project_documents_storage_read ON storage.objects USING (
  bucket_id = 'project-documents' AND public.is_active_user()
  AND EXISTS (SELECT 1 FROM public.project_documents d WHERE d.file_path = storage.objects.name));
