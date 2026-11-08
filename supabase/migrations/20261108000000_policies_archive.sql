-- =============================================================================
-- DDSE Migration: Policies Archive System
--
-- This migration implements the Policies Archive module:
-- 1. Create policies table with structured metadata (promulgation, review, authority)
-- 2. Create storage bucket 'policy-documents' for secure archival files
-- 3. Add military rank-aligned RLS policies for high-level roles:
--    - Supreme Command: platform_owner, super_admin (Clearance 6)
--    - Executive Command: director (Clearance 6)
--    - Tactical Command: commander (Clearance 5)
--    - Administrative Authority: admin (Clearance 4)
--    - Oversight: auditor (Clearance 4)
-- 4. Storage access policies for policy documents
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 1. Policies table
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.policies (
  id                    uuid          PRIMARY KEY DEFAULT gen_random_uuid(),
  policy_number         text          NOT NULL UNIQUE,
  title                 text          NOT NULL,
  promulgation_date     date          NOT NULL,
  approving_authority   text          NOT NULL,
  last_review_date      date          NOT NULL,
  classification        text          NOT NULL DEFAULT 'RESTRICTED'
                        CHECK (classification IN ('UNCLASSIFIED', 'RESTRICTED', 'CONFIDENTIAL', 'SECRET', 'TOP SECRET')),
  category              text          NOT NULL DEFAULT 'Standard & Evaluation',
  status                text          NOT NULL DEFAULT 'active'
                        CHECK (status IN ('active', 'under_review', 'superseded', 'archived')),
  summary               text,
  file_url              text,
  file_name             text,
  file_size             integer,
  created_by            uuid          REFERENCES auth.users(id) ON DELETE SET NULL,
  created_at            timestamptz   NOT NULL DEFAULT now(),
  updated_at            timestamptz   NOT NULL DEFAULT now()
);

COMMENT ON TABLE public.policies IS
  'Policies Archive storing official defense directives, promulgation dates, approving authorities, and document references.';

COMMENT ON COLUMN public.policies.policy_number IS
  'Official standard serial / reference number (e.g., DDSE/POL/2024/001).';

COMMENT ON COLUMN public.policies.promulgation_date IS
  'Date of official enactment and formal promulgation by military command.';

COMMENT ON COLUMN public.policies.approving_authority IS
  'Command authority or board that approved and ratified the policy (e.g. Chief of Defence Staff).';

COMMENT ON COLUMN public.policies.last_review_date IS
  'Date of most recent periodic doctrinal review.';

-- Create indexes for efficient querying and sorting
CREATE INDEX IF NOT EXISTS idx_policies_promulgation_date ON public.policies(promulgation_date DESC);
CREATE INDEX IF NOT EXISTS idx_policies_last_review_date ON public.policies(last_review_date DESC);
CREATE INDEX IF NOT EXISTS idx_policies_category ON public.policies(category);
CREATE INDEX IF NOT EXISTS idx_policies_classification ON public.policies(classification);
CREATE INDEX IF NOT EXISTS idx_policies_status ON public.policies(status);

-- ---------------------------------------------------------------------------
-- 2. Storage bucket: policy-documents
-- ---------------------------------------------------------------------------

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'policy-documents',
  'policy-documents',
  false,
  52428800, -- 50MB
  ARRAY['application/pdf',
        'application/msword',
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document']
)
ON CONFLICT (id) DO UPDATE SET
  file_size_limit = 52428800,
  allowed_mime_types = ARRAY['application/pdf', 'application/msword', 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'];

-- ---------------------------------------------------------------------------
-- 3. Row Level Security: Policies
-- ---------------------------------------------------------------------------

ALTER TABLE public.policies ENABLE ROW LEVEL SECURITY;

-- Read policy: High level roles (Platform Owner, Super Admin, Director, Commander, Admin, Auditor)
CREATE POLICY policies_read_access ON public.policies
  FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
      AND (
        up.is_platform_owner = true
        OR up.role_code IN ('platform_owner', 'super_admin', 'director', 'commander', 'admin', 'auditor')
      )
    )
  );

-- Insert policy: High level operational & executive roles
CREATE POLICY policies_insert_access ON public.policies
  FOR INSERT
  TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
      AND (
        up.is_platform_owner = true
        OR up.role_code IN ('platform_owner', 'super_admin', 'director', 'commander', 'admin')
      )
    )
  );

-- Update policy: Executive & admin roles
CREATE POLICY policies_update_access ON public.policies
  FOR UPDATE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
      AND (
        up.is_platform_owner = true
        OR up.role_code IN ('platform_owner', 'super_admin', 'director', 'admin')
      )
    )
  );

-- Delete policy: Executive leadership & platform owners
CREATE POLICY policies_delete_access ON public.policies
  FOR DELETE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
      AND (
        up.is_platform_owner = true
        OR up.role_code IN ('platform_owner', 'super_admin', 'director', 'admin')
      )
    )
  );

-- ---------------------------------------------------------------------------
-- 4. Row Level Security: Storage (policy-documents)
-- ---------------------------------------------------------------------------

CREATE POLICY policy_documents_storage_select ON storage.objects
  FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'policy-documents'
    AND EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
      AND (
        up.is_platform_owner = true
        OR up.role_code IN ('platform_owner', 'super_admin', 'director', 'commander', 'admin', 'auditor')
      )
    )
  );

CREATE POLICY policy_documents_storage_insert ON storage.objects
  FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'policy-documents'
    AND EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
      AND (
        up.is_platform_owner = true
        OR up.role_code IN ('platform_owner', 'super_admin', 'director', 'commander', 'admin')
      )
    )
  );

CREATE POLICY policy_documents_storage_delete ON storage.objects
  FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'policy-documents'
    AND EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
      AND (
        up.is_platform_owner = true
        OR up.role_code IN ('platform_owner', 'super_admin', 'director', 'admin')
      )
    )
  );
