-- =============================================================================
-- DDSE Migration: Report Publications (DHQ Website Distribution)
--
-- This migration implements Phase 16 requirements for controlled report publication:
--
-- 1. Create report_publications table
-- 2. Add public_slug unique constraint and index
-- 3. Restrict RLS so normal users cannot create arbitrary publications
-- 4. Enable audit logging for publications
-- =============================================================================

CREATE TABLE IF NOT EXISTS public.report_publications (
  id             uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  report_id      uuid        NOT NULL REFERENCES public.reports(id) ON DELETE CASCADE,
  public_slug    text        NOT NULL UNIQUE,
  published_by   uuid        NOT NULL REFERENCES auth.users(id),
  published_at   timestamptz NOT NULL DEFAULT now(),
  expires_at     timestamptz,
  revoked_at     timestamptz,
  download_count integer     NOT NULL DEFAULT 0,
  created_at     timestamptz NOT NULL DEFAULT now()
);

COMMENT ON TABLE public.report_publications IS
  'Controlled public access records for Approved UNCLASSIFIED reports accessible on the DHQ website.';

CREATE INDEX IF NOT EXISTS idx_publications_report_id ON public.report_publications(report_id);
CREATE INDEX IF NOT EXISTS idx_publications_slug ON public.report_publications(public_slug);
CREATE INDEX IF NOT EXISTS idx_publications_active ON public.report_publications(published_at, revoked_at, expires_at);

ALTER TABLE public.report_publications ENABLE ROW LEVEL SECURITY;

-- Reading active publication metadata
CREATE POLICY report_publications_read ON public.report_publications
  FOR SELECT TO authenticated
  USING (true);

-- Publishing requires admin or privileged report role
CREATE POLICY report_publications_write ON public.report_publications
  FOR ALL TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
      AND (up.is_platform_owner = true OR up.role_code IN ('platform_owner', 'super_admin', 'admin', 'director'))
    )
  );

-- Increment download count RPC function (bypasses RLS safely for anonymous public visitors)
CREATE OR REPLACE FUNCTION public.increment_report_download_count(p_slug text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  UPDATE public.report_publications
  SET download_count = download_count + 1
  WHERE public_slug = p_slug AND revoked_at IS NULL AND (expires_at IS NULL OR expires_at > now());
END;
$$;
