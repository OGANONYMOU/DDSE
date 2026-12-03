-- DDSE schema repair for project dmxqdchijnooakpqufde. REVIEW BEFORE RUNNING.
-- Generated from supabase/migrations. Runs in one transaction: all or nothing.
-- The current public schema is renamed to legacy_public (nothing is deleted),
-- then a fresh public schema is built from the migrations.
-- Legacy rows (e.g. public.personnel) are NOT copied across.
BEGIN;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
ALTER SCHEMA public RENAME TO legacy_public;
REVOKE ALL ON SCHEMA legacy_public FROM PUBLIC, anon, authenticated;
CREATE SCHEMA public;
GRANT USAGE ON SCHEMA public TO PUBLIC, anon, authenticated, service_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO anon, authenticated, service_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON FUNCTIONS TO anon, authenticated, service_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON SEQUENCES TO anon, authenticated, service_role;
SET LOCAL search_path = public, extensions;

-- >>>>>>>>>> 20260518113307_init_schema.sql
-- DDSE Supabase Backend Schema
-- Comprehensive PostgreSQL schema for auth, users, inspections, and operations

-- ============================================================================
-- USER & AUTHENTICATION
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.user_profiles (
  id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name text NOT NULL,
  service_number text NOT NULL UNIQUE,
  role_code text NOT NULL DEFAULT 'base_soldier',
  directorate_code text NOT NULL,
  status text NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'inactive', 'pending', 'suspended')),
  mfa_required boolean NOT NULL DEFAULT false,
  mfa_enrolled boolean NOT NULL DEFAULT false,
  must_change_password boolean NOT NULL DEFAULT false,
  is_platform_owner boolean NOT NULL DEFAULT false,
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.registration_approvals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  requested_role_code text NOT NULL,
  directorate_code text NOT NULL,
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
  decision_by uuid REFERENCES auth.users(id),
  decision_notes text,
  created_at timestamptz DEFAULT now(),
  decided_at timestamptz
);

-- ============================================================================
-- CATALOG & MODULE DEFINITIONS
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.modules (
  code text PRIMARY KEY,
  title text NOT NULL,
  description text,
  classification text DEFAULT 'general' CHECK (classification IN ('general', 'restricted_security', 'restricted_armoury')),
  created_at timestamptz DEFAULT now()
);

-- ============================================================================
-- INSPECTIONS
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.inspections (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  module_code text NOT NULL REFERENCES public.modules(code),
  title text NOT NULL,
  directorate_code text NOT NULL,
  formation_code text,
  unit_code text,
  subject_name text,
  subject_reference text,
  status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'in_progress', 'submitted', 'under_review', 'approved', 'completed', 'rejected')),
  created_by uuid NOT NULL REFERENCES auth.users(id),
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.inspection_sections (
  id text PRIMARY KEY,
  inspection_id uuid NOT NULL REFERENCES public.inspections(id) ON DELETE CASCADE,
  title text NOT NULL,
  display_order integer DEFAULT 0
);

CREATE TABLE IF NOT EXISTS public.inspection_items (
  id text PRIMARY KEY,
  section_id text NOT NULL REFERENCES public.inspection_sections(id) ON DELETE CASCADE,
  code text,
  prompt text,
  weight integer DEFAULT 10,
  response_type text CHECK (response_type IN ('yes_no', 'score_5', 'narrative', 'checklist')),
  UNIQUE(section_id, id)
);

CREATE TABLE IF NOT EXISTS public.inspection_responses (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  inspection_id uuid NOT NULL REFERENCES public.inspections(id) ON DELETE CASCADE,
  item_id text NOT NULL,
  response_value text,
  numeric_score numeric(3,2),
  severity text CHECK (severity IN ('critical', 'major', 'minor', 'observation')),
  immediate_risk boolean DEFAULT false,
  remarks text,
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now(),
  UNIQUE(inspection_id, item_id)
);

CREATE TABLE IF NOT EXISTS public.findings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  inspection_id uuid NOT NULL REFERENCES public.inspections(id) ON DELETE CASCADE,
  item_id text,
  title text NOT NULL,
  detail text,
  severity text NOT NULL CHECK (severity IN ('critical', 'major', 'minor', 'observation')),
  status text NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'in_progress', 'resolved', 'verified')),
  created_at timestamptz DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.corrective_actions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  inspection_id uuid NOT NULL REFERENCES public.inspections(id) ON DELETE CASCADE,
  title text NOT NULL,
  detail text,
  status text NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'in_progress', 'closed')),
  stop_work_issued boolean DEFAULT false,
  created_at timestamptz DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.review_comments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  inspection_id uuid NOT NULL REFERENCES public.inspections(id) ON DELETE CASCADE,
  finding_id uuid REFERENCES public.findings(id) ON DELETE CASCADE,
  parent_comment_id uuid REFERENCES public.review_comments(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES auth.users(id),
  body text NOT NULL,
  resolved_at timestamptz,
  created_at timestamptz DEFAULT now()
);

-- ============================================================================
-- EVIDENCE & STORAGE
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.evidence (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  inspection_id uuid NOT NULL REFERENCES public.inspections(id) ON DELETE CASCADE,
  section_id text,
  item_id text,
  file_name text NOT NULL,
  content_type text NOT NULL,
  size_bytes bigint NOT NULL,
  classification text DEFAULT 'official' CHECK (classification IN ('official', 'confidential', 'secret')),
  storage_path text NOT NULL UNIQUE,
  created_at timestamptz DEFAULT now()
);

-- ============================================================================
-- INDEXES
-- ============================================================================

CREATE INDEX IF NOT EXISTS idx_user_profiles_service_number ON public.user_profiles(service_number);
CREATE INDEX IF NOT EXISTS idx_user_profiles_role_code ON public.user_profiles(role_code);
CREATE INDEX IF NOT EXISTS idx_registration_approvals_status ON public.registration_approvals(status);
CREATE INDEX IF NOT EXISTS idx_registration_approvals_user_id ON public.registration_approvals(user_id);
CREATE INDEX IF NOT EXISTS idx_inspections_module_code ON public.inspections(module_code);
CREATE INDEX IF NOT EXISTS idx_inspections_status ON public.inspections(status);
CREATE INDEX IF NOT EXISTS idx_inspections_created_by ON public.inspections(created_by);
CREATE INDEX IF NOT EXISTS idx_inspections_directorate ON public.inspections(directorate_code);
CREATE INDEX IF NOT EXISTS idx_inspection_responses_inspection_id ON public.inspection_responses(inspection_id);
CREATE INDEX IF NOT EXISTS idx_findings_inspection_id ON public.findings(inspection_id);
CREATE INDEX IF NOT EXISTS idx_findings_status ON public.findings(status);
CREATE INDEX IF NOT EXISTS idx_corrective_actions_inspection_id ON public.corrective_actions(inspection_id);
CREATE INDEX IF NOT EXISTS idx_review_comments_inspection_id ON public.review_comments(inspection_id);
CREATE INDEX IF NOT EXISTS idx_review_comments_finding_id ON public.review_comments(finding_id);
CREATE INDEX IF NOT EXISTS idx_evidence_inspection_id ON public.evidence(inspection_id);

-- ============================================================================
-- ROW LEVEL SECURITY (RLS)
-- ============================================================================

ALTER TABLE public.user_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.registration_approvals ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.modules ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.inspections ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.inspection_sections ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.inspection_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.inspection_responses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.findings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.corrective_actions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.review_comments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.evidence ENABLE ROW LEVEL SECURITY;

-- user_profiles
CREATE POLICY user_profiles_self_read ON public.user_profiles
  FOR SELECT USING (auth.uid() = id);

CREATE POLICY user_profiles_authenticated_read ON public.user_profiles
  FOR SELECT USING (auth.uid() IS NOT NULL);

CREATE POLICY user_profiles_self_insert ON public.user_profiles
  FOR INSERT WITH CHECK (auth.uid() = id);

CREATE POLICY user_profiles_admin_update ON public.user_profiles
  FOR UPDATE USING (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid() AND up.is_platform_owner = true
    )
  );

-- registration_approvals
CREATE POLICY registration_approvals_self_read ON public.registration_approvals
  FOR SELECT USING (auth.uid() = user_id);

CREATE POLICY registration_approvals_self_insert ON public.registration_approvals
  FOR INSERT WITH CHECK (auth.uid() = user_id);

CREATE POLICY registration_approvals_admin_all ON public.registration_approvals
  FOR ALL USING (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid() AND up.is_platform_owner = true
    )
  );

-- modules: readable by all authenticated users
CREATE POLICY modules_read ON public.modules
  FOR SELECT USING (auth.uid() IS NOT NULL);

-- inspections
CREATE POLICY inspections_creator_read ON public.inspections
  FOR SELECT USING (auth.uid() = created_by);

CREATE POLICY inspections_directorate_read ON public.inspections
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid() AND up.directorate_code = inspections.directorate_code
    )
  );

CREATE POLICY inspections_admin_read ON public.inspections
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid() AND up.is_platform_owner = true
    )
  );

CREATE POLICY inspections_insert ON public.inspections
  FOR INSERT WITH CHECK (auth.uid() = created_by);

CREATE POLICY inspections_creator_update ON public.inspections
  FOR UPDATE USING (auth.uid() = created_by);

CREATE POLICY inspections_admin_update ON public.inspections
  FOR UPDATE USING (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid() AND up.is_platform_owner = true
    )
  );

-- inspection_sections
CREATE POLICY inspection_sections_read ON public.inspection_sections
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.inspections i
      WHERE i.id = inspection_sections.inspection_id
      AND (
        i.created_by = auth.uid()
        OR EXISTS (SELECT 1 FROM public.user_profiles up WHERE up.id = auth.uid() AND up.directorate_code = i.directorate_code)
        OR EXISTS (SELECT 1 FROM public.user_profiles up WHERE up.id = auth.uid() AND up.is_platform_owner = true)
      )
    )
  );

CREATE POLICY inspection_sections_insert ON public.inspection_sections
  FOR INSERT WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.inspections i
      WHERE i.id = inspection_sections.inspection_id AND i.created_by = auth.uid()
    )
  );

-- inspection_items
CREATE POLICY inspection_items_read ON public.inspection_items
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.inspection_sections s
      JOIN public.inspections i ON i.id = s.inspection_id
      WHERE s.id = inspection_items.section_id
      AND (
        i.created_by = auth.uid()
        OR EXISTS (SELECT 1 FROM public.user_profiles up WHERE up.id = auth.uid() AND up.directorate_code = i.directorate_code)
        OR EXISTS (SELECT 1 FROM public.user_profiles up WHERE up.id = auth.uid() AND up.is_platform_owner = true)
      )
    )
  );

CREATE POLICY inspection_items_insert ON public.inspection_items
  FOR INSERT WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.inspection_sections s
      JOIN public.inspections i ON i.id = s.inspection_id
      WHERE s.id = inspection_items.section_id AND i.created_by = auth.uid()
    )
  );

-- inspection_responses
CREATE POLICY inspection_responses_read ON public.inspection_responses
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.inspections i
      WHERE i.id = inspection_responses.inspection_id
      AND (
        i.created_by = auth.uid()
        OR EXISTS (SELECT 1 FROM public.user_profiles up WHERE up.id = auth.uid() AND up.directorate_code = i.directorate_code)
        OR EXISTS (SELECT 1 FROM public.user_profiles up WHERE up.id = auth.uid() AND up.is_platform_owner = true)
      )
    )
  );

CREATE POLICY inspection_responses_insert ON public.inspection_responses
  FOR INSERT WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.inspections i
      WHERE i.id = inspection_responses.inspection_id AND i.created_by = auth.uid()
    )
  );

CREATE POLICY inspection_responses_update ON public.inspection_responses
  FOR UPDATE USING (
    EXISTS (
      SELECT 1 FROM public.inspections i
      WHERE i.id = inspection_responses.inspection_id AND i.created_by = auth.uid()
    )
  );

-- findings
CREATE POLICY findings_read ON public.findings
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.inspections i
      WHERE i.id = findings.inspection_id
      AND (
        i.created_by = auth.uid()
        OR EXISTS (SELECT 1 FROM public.user_profiles up WHERE up.id = auth.uid() AND up.directorate_code = i.directorate_code)
        OR EXISTS (SELECT 1 FROM public.user_profiles up WHERE up.id = auth.uid() AND up.is_platform_owner = true)
      )
    )
  );

CREATE POLICY findings_insert ON public.findings
  FOR INSERT WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.inspections i
      WHERE i.id = findings.inspection_id AND i.created_by = auth.uid()
    )
  );

CREATE POLICY findings_update ON public.findings
  FOR UPDATE USING (
    EXISTS (
      SELECT 1 FROM public.inspections i
      WHERE i.id = findings.inspection_id
      AND (
        i.created_by = auth.uid()
        OR EXISTS (SELECT 1 FROM public.user_profiles up WHERE up.id = auth.uid() AND up.is_platform_owner = true)
      )
    )
  );

CREATE POLICY findings_delete ON public.findings
  FOR DELETE USING (
    EXISTS (
      SELECT 1 FROM public.inspections i
      WHERE i.id = findings.inspection_id
      AND (
        i.created_by = auth.uid()
        OR EXISTS (SELECT 1 FROM public.user_profiles up WHERE up.id = auth.uid() AND up.is_platform_owner = true)
      )
    )
  );

-- corrective_actions
CREATE POLICY corrective_actions_read ON public.corrective_actions
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.inspections i
      WHERE i.id = corrective_actions.inspection_id
      AND (
        i.created_by = auth.uid()
        OR EXISTS (SELECT 1 FROM public.user_profiles up WHERE up.id = auth.uid() AND up.directorate_code = i.directorate_code)
        OR EXISTS (SELECT 1 FROM public.user_profiles up WHERE up.id = auth.uid() AND up.is_platform_owner = true)
      )
    )
  );

CREATE POLICY corrective_actions_insert ON public.corrective_actions
  FOR INSERT WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.inspections i
      WHERE i.id = corrective_actions.inspection_id AND i.created_by = auth.uid()
    )
  );

-- review_comments
CREATE POLICY review_comments_read ON public.review_comments
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.inspections i
      WHERE i.id = review_comments.inspection_id
      AND (
        i.created_by = auth.uid()
        OR EXISTS (SELECT 1 FROM public.user_profiles up WHERE up.id = auth.uid() AND up.directorate_code = i.directorate_code)
        OR EXISTS (SELECT 1 FROM public.user_profiles up WHERE up.id = auth.uid() AND up.is_platform_owner = true)
      )
    )
  );

CREATE POLICY review_comments_insert ON public.review_comments
  FOR INSERT WITH CHECK (auth.uid() = user_id);

CREATE POLICY review_comments_update ON public.review_comments
  FOR UPDATE USING (auth.uid() = user_id);

-- evidence
CREATE POLICY evidence_read ON public.evidence
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.inspections i
      WHERE i.id = evidence.inspection_id
      AND (
        i.created_by = auth.uid()
        OR EXISTS (SELECT 1 FROM public.user_profiles up WHERE up.id = auth.uid() AND (up.directorate_code = i.directorate_code OR up.is_platform_owner = true))
      )
    )
  );

CREATE POLICY evidence_insert ON public.evidence
  FOR INSERT WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.inspections i
      WHERE i.id = evidence.inspection_id AND i.created_by = auth.uid()
    )
  );

-- ============================================================================
-- SEED DATA
-- ============================================================================

INSERT INTO public.modules (code, title, description, classification) VALUES
  ('armoury', 'Armoury Management', 'Weapons inventory and security inspections', 'restricted_armoury'),
  ('magazine', 'Magazine Operations', 'Ammunition storage and handling inspections', 'restricted_security'),
  ('general_security', 'General Security', 'Perimeter and facility security assessments', 'general'),
  ('jtf_readiness', 'JTF Readiness', 'Joint Task Force operational readiness evaluations', 'restricted_security'),
  ('personnel', 'Personnel Management', 'Human resources and welfare assessments', 'general')
ON CONFLICT (code) DO NOTHING;

-- ============================================================================
-- TRIGGER: Create user profile on auth signup
-- ============================================================================

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.user_profiles (
    id,
    full_name,
    service_number,
    role_code,
    directorate_code,
    status,
    must_change_password
  )
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data->>'fullName', NEW.raw_user_meta_data->>'full_name', 'New User'),
    COALESCE(NEW.raw_user_meta_data->>'serviceNumber', split_part(NEW.email, '@', 1)),
    COALESCE(NEW.raw_user_meta_data->>'roleCode', 'base_soldier'),
    COALESCE(NEW.raw_user_meta_data->>'directorateCode', 'unassigned'),
    'pending',
    false
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_new_user();

-- ============================================================================
-- FUNCTION: Approve or reject registration
-- ============================================================================

CREATE OR REPLACE FUNCTION public.process_registration_decision(
  p_approval_id uuid,
  p_decision text,
  p_notes text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_approval public.registration_approvals;
BEGIN
  IF p_decision NOT IN ('approved', 'rejected') THEN
    RETURN jsonb_build_object('success', false, 'error', 'Invalid decision');
  END IF;

  SELECT * INTO v_approval FROM public.registration_approvals WHERE id = p_approval_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'error', 'Approval not found');
  END IF;

  UPDATE public.registration_approvals
  SET status = p_decision, decision_by = auth.uid(), decision_notes = p_notes, decided_at = now()
  WHERE id = p_approval_id;

  IF p_decision = 'approved' THEN
    UPDATE public.user_profiles
    SET status = 'active', role_code = v_approval.requested_role_code,
        directorate_code = v_approval.directorate_code, updated_at = now()
    WHERE id = v_approval.user_id;
  ELSE
    UPDATE public.user_profiles SET status = 'inactive', updated_at = now()
    WHERE id = v_approval.user_id;
  END IF;

  RETURN jsonb_build_object('success', true, 'message', 'Decision recorded');
END;
$$;

-- ============================================================================
-- FUNCTION: Validate status transition
-- ============================================================================

CREATE OR REPLACE FUNCTION public.is_valid_inspection_transition(
  p_current text,
  p_next text
)
RETURNS boolean
LANGUAGE plpgsql
IMMUTABLE
AS $$
BEGIN
  RETURN (
    (p_current = 'draft'        AND p_next IN ('in_progress', 'submitted'))
    OR (p_current = 'in_progress'  AND p_next IN ('submitted', 'draft'))
    OR (p_current = 'submitted'    AND p_next IN ('under_review', 'draft'))
    OR (p_current = 'under_review' AND p_next IN ('approved', 'rejected', 'draft'))
    OR (p_current = 'approved'     AND p_next = 'completed')
    OR (p_current = 'rejected'     AND p_next = 'draft')
  );
END;
$$;

-- ============================================================================
-- FUNCTION: Calculate inspection score
-- ============================================================================

CREATE OR REPLACE FUNCTION public.calculate_inspection_score(p_inspection_id uuid)
RETURNS numeric
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_total_weight integer;
  v_weighted_score numeric;
BEGIN
  SELECT SUM(ii.weight) INTO v_total_weight
  FROM public.inspection_items ii
  JOIN public.inspection_sections s ON s.id = ii.section_id
  WHERE s.inspection_id = p_inspection_id;

  SELECT SUM(ir.numeric_score * ii.weight) INTO v_weighted_score
  FROM public.inspection_responses ir
  JOIN public.inspection_items ii ON ii.id = ir.item_id
  JOIN public.inspection_sections s ON s.id = ii.section_id
  WHERE s.inspection_id = p_inspection_id;

  IF v_total_weight IS NULL OR v_total_weight = 0 THEN RETURN 0; END IF;

  RETURN LEAST(ROUND((v_weighted_score / (v_total_weight * 5)) * 100, 2), 100);
END;
$$;

-- ============================================================================
-- STORAGE BUCKET: evidence
-- ============================================================================

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'evidence',
  'evidence',
  false,
  52428800,
  ARRAY['image/jpeg','image/png','image/gif','image/webp','application/pdf',
        'application/msword','application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'application/vnd.ms-excel','application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        'video/mp4','video/quicktime']
)
ON CONFLICT (id) DO NOTHING;

CREATE POLICY evidence_storage_read ON storage.objects
  FOR SELECT USING (
    bucket_id = 'evidence'
    AND auth.uid() IS NOT NULL
  );

CREATE POLICY evidence_storage_insert ON storage.objects
  FOR INSERT WITH CHECK (
    bucket_id = 'evidence'
    AND auth.uid() IS NOT NULL
  );


-- >>>>>>>>>> 20260518200000_superadmin_bootstrap.sql
-- ============================================================================
-- SUPERADMIN BOOTSTRAP
-- Grants platform_owner status to designated superadmin email addresses.
-- Safe to run multiple times (idempotent).
-- ============================================================================

-- ============================================================================
-- 1. Store canonical superadmin emails in a config table
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.superadmin_emails (
  email text PRIMARY KEY,
  added_at timestamptz DEFAULT now()
);

INSERT INTO public.superadmin_emails (email) VALUES
  ('adegbesanadebola1@gmail.com'),
  ('validdarkmode@gmail.com')
ON CONFLICT (email) DO NOTHING;

-- Only platform owners can read this table; no external write access
ALTER TABLE public.superadmin_emails ENABLE ROW LEVEL SECURITY;

CREATE POLICY superadmin_emails_read ON public.superadmin_emails
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.user_profiles
      WHERE id = auth.uid() AND is_platform_owner = true
    )
  );

-- ============================================================================
-- 2. Helper: check if an email is a designated superadmin
-- ============================================================================

CREATE OR REPLACE FUNCTION public.is_superadmin_email(p_email text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (SELECT 1 FROM public.superadmin_emails WHERE email = lower(p_email));
$$;

-- ============================================================================
-- 3. Update signup trigger to auto-activate superadmins
-- ============================================================================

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

  -- Derive a service_number: use metadata if present, else strip domain from email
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
    is_platform_owner,
    mfa_required,
    mfa_enrolled,
    must_change_password
  )
  VALUES (
    NEW.id,
    COALESCE(
      NULLIF(NEW.raw_user_meta_data->>'fullName', ''),
      NULLIF(NEW.raw_user_meta_data->>'full_name', ''),
      'DDSE Admin'
    ),
    v_service_number,
    CASE WHEN v_is_superadmin THEN 'platform_owner' ELSE
      COALESCE(NULLIF(NEW.raw_user_meta_data->>'roleCode', ''), 'base_soldier')
    END,
    CASE WHEN v_is_superadmin THEN 'admin' ELSE
      COALESCE(NULLIF(NEW.raw_user_meta_data->>'directorateCode', ''), 'unassigned')
    END,
    CASE WHEN v_is_superadmin THEN 'active' ELSE 'pending' END,
    v_is_superadmin,
    false,
    false,
    false
  )
  ON CONFLICT (id) DO UPDATE SET
    role_code          = CASE WHEN v_is_superadmin THEN 'platform_owner' ELSE user_profiles.role_code END,
    directorate_code   = CASE WHEN v_is_superadmin THEN 'admin'          ELSE user_profiles.directorate_code END,
    status             = CASE WHEN v_is_superadmin THEN 'active'         ELSE user_profiles.status END,
    is_platform_owner  = v_is_superadmin OR user_profiles.is_platform_owner,
    updated_at         = now();

  RETURN NEW;
END;
$$;

-- Re-attach trigger (replace old one)
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_new_user();

-- ============================================================================
-- 4. Promote any superadmin emails that ALREADY exist in auth.users
--    (idempotent upsert — safe on every migration run)
-- ============================================================================

DO $$
DECLARE
  r RECORD;
  v_service_number text;
BEGIN
  FOR r IN
    SELECT au.id, au.email, au.raw_user_meta_data
    FROM auth.users au
    WHERE lower(au.email) IN (
      SELECT email FROM public.superadmin_emails
    )
  LOOP
    v_service_number := COALESCE(
      NULLIF(r.raw_user_meta_data->>'serviceNumber', ''),
      split_part(r.email, '@', 1)
    );

    INSERT INTO public.user_profiles (
      id,
      full_name,
      service_number,
      role_code,
      directorate_code,
      status,
      is_platform_owner,
      mfa_required,
      mfa_enrolled,
      must_change_password
    )
    VALUES (
      r.id,
      COALESCE(
        NULLIF(r.raw_user_meta_data->>'fullName', ''),
        NULLIF(r.raw_user_meta_data->>'full_name', ''),
        'DDSE Admin'
      ),
      v_service_number,
      'platform_owner',
      'admin',
      'active',
      true,
      false,
      false,
      false
    )
    ON CONFLICT (id) DO UPDATE SET
      role_code         = 'platform_owner',
      directorate_code  = 'admin',
      status            = 'active',
      is_platform_owner = true,
      updated_at        = now();

    RAISE NOTICE 'Superadmin privileges granted to: %', r.email;
  END LOOP;
END;
$$;

-- ============================================================================
-- 5. RLS: ensure superadmins (is_platform_owner) can always read/write
--    their own profile regardless of status
-- ============================================================================

-- Drop and recreate admin self-read to cover superadmins regardless of status
DROP POLICY IF EXISTS user_profiles_self_read ON public.user_profiles;
CREATE POLICY user_profiles_self_read ON public.user_profiles
  FOR SELECT USING (auth.uid() = id);

-- Superadmins can update any user profile
DROP POLICY IF EXISTS user_profiles_admin_update ON public.user_profiles;
CREATE POLICY user_profiles_admin_update ON public.user_profiles
  FOR UPDATE USING (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid() AND up.is_platform_owner = true
    )
  );


-- >>>>>>>>>> 20260522000000_expand_roles.sql
-- =============================================================================
-- DDSE Migration: Expand role system from 3 → 11 roles + clearance levels
--
-- NOTE: This migration originally targeted a `public.personnel` table and a
-- `public.my_role()` helper that were never part of the deployed schema (they
-- belonged to an early draft in schema.sql that was superseded by
-- `public.user_profiles` in 20260518113307_init_schema.sql). It failed to
-- apply. Rewritten below to target the real table/columns. The role-based RLS
-- helper functions (`my_role_code()`, `my_clearance()`, `is_admin_or_above()`)
-- and policy updates this migration originally attempted are already defined
-- correctly against `user_profiles` in 20260530000001_production_remediation.sql,
-- so they are not duplicated here.
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 1. Add clearance_level as a stored generated column (auto-derived from role_code)
-- ---------------------------------------------------------------------------
alter table public.user_profiles
  add column if not exists clearance_level integer generated always as (
    case role_code
      when 'platform_owner'      then 6
      when 'super_admin'         then 6
      when 'director'            then 6
      when 'commander'           then 5
      when 'admin'               then 4
      when 'armoury_officer'     then 4
      when 'auditor'             then 4
      when 'engineering_officer' then 3
      when 'safety_officer'      then 3
      when 'logistics_officer'   then 3
      when 'inspection_officer'  then 2
      when 'staff'               then 2
      else                            1
    end
  ) stored;

-- ---------------------------------------------------------------------------
-- 2. Add command_jurisdiction for commanders (nullable — only commanders need it)
-- ---------------------------------------------------------------------------
alter table public.user_profiles
  add column if not exists command_jurisdiction text;

comment on column public.user_profiles.clearance_level     is 'Security clearance 1-6, auto-derived from role_code.';
comment on column public.user_profiles.command_jurisdiction is 'Unit/base code for commanders; null for other roles.';

-- ---------------------------------------------------------------------------
-- 3. Index clearance_level for fast clearance-based queries
-- ---------------------------------------------------------------------------
create index if not exists idx_user_profiles_clearance
  on public.user_profiles (clearance_level);


-- >>>>>>>>>> 20260530000001_production_remediation.sql
-- =============================================================================
-- DDSE Production Remediation Migration
-- Covers findings C-2 through C-10 from the pre-production security review.
-- Safe to run against a fresh or existing database (uses IF NOT EXISTS / IF EXISTS).
-- =============================================================================

-- ============================================================================
-- HELPER FUNCTIONS  (used by RLS policies below)
-- ============================================================================

CREATE OR REPLACE FUNCTION public.my_role_code()
RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT role_code FROM public.user_profiles WHERE id = auth.uid();
$$;

CREATE OR REPLACE FUNCTION public.my_clearance()
RETURNS integer
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT CASE my_role_code()
    WHEN 'platform_owner'       THEN 6
    WHEN 'super_admin'          THEN 6
    WHEN 'director'             THEN 6
    WHEN 'commander'            THEN 5
    WHEN 'admin'                THEN 4
    WHEN 'armoury_officer'      THEN 4
    WHEN 'auditor'              THEN 4
    WHEN 'engineering_officer'  THEN 3
    WHEN 'safety_officer'       THEN 3
    WHEN 'logistics_officer'    THEN 3
    WHEN 'inspection_officer'   THEN 2
    WHEN 'staff'                THEN 2
    ELSE 1
  END;
$$;

CREATE OR REPLACE FUNCTION public.is_admin_or_above()
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT (
    EXISTS (SELECT 1 FROM public.user_profiles WHERE id = auth.uid() AND is_platform_owner = true)
    OR my_role_code() IN ('super_admin','director','commander','admin','auditor')
  );
$$;

CREATE OR REPLACE FUNCTION public.my_directorate()
RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT directorate_code FROM public.user_profiles WHERE id = auth.uid();
$$;

-- Auto-update trigger function (reusable)
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

-- ============================================================================
-- C-2: PROJECTS MODULE
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.projects (
  id               uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  project_code     text        NOT NULL UNIQUE,
  title            text        NOT NULL,
  type             text        NOT NULL CHECK (type IN ('New Construction','Rehabilitation','Extension','Maintenance')),
  status           text        NOT NULL DEFAULT 'planning'
                               CHECK (status IN ('planning','in_progress','completed','on_hold','cancelled')),
  priority         text        NOT NULL DEFAULT 'ROUTINE'
                               CHECK (priority IN ('ROUTINE','PRIORITY','URGENT','EMERGENCY')),
  risk_level       text        NOT NULL DEFAULT 'LOW'
                               CHECK (risk_level IN ('LOW','MEDIUM','HIGH','CRITICAL')),
  location         text        NOT NULL,
  directorate_code text        NOT NULL,
  contractor       text,
  lead_inspector_id   uuid     REFERENCES auth.users(id),
  lead_inspector_name text,
  budget_ngn       numeric(15,2),
  completion_percent integer   DEFAULT 0 CHECK (completion_percent >= 0 AND completion_percent <= 100),
  start_date       date,
  end_date         date,
  classification   text        DEFAULT 'INTERNAL'
                               CHECK (classification IN ('PUBLIC','INTERNAL','RESTRICTED','CONFIDENTIAL','SECRET','TOP_SECRET')),
  final_score      numeric(5,2),
  notes            text,
  created_by       uuid        NOT NULL REFERENCES auth.users(id),
  updated_by       uuid        REFERENCES auth.users(id),
  created_at       timestamptz DEFAULT now(),
  updated_at       timestamptz DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.project_milestones (
  id             uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  project_id     uuid        NOT NULL REFERENCES public.projects(id) ON DELETE CASCADE,
  title          text        NOT NULL,
  target_date    date,
  completed_date date,
  status         text        NOT NULL DEFAULT 'upcoming'
                             CHECK (status IN ('completed','in_progress','upcoming','delayed')),
  display_order  integer     DEFAULT 0,
  notes          text,
  created_by     uuid        NOT NULL REFERENCES auth.users(id),
  created_at     timestamptz DEFAULT now(),
  updated_at     timestamptz DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.project_budget_items (
  id             uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  project_id     uuid        NOT NULL REFERENCES public.projects(id) ON DELETE CASCADE,
  description    text        NOT NULL,
  category       text        NOT NULL CHECK (category IN ('Labour','Materials','Equipment','Preliminaries','Contingency','Other')),
  quantity       numeric(12,3),
  unit           text,
  unit_rate_ngn  numeric(12,2),
  amount_ngn     numeric(15,2) NOT NULL,
  boq_revision   integer     DEFAULT 1,
  approved       boolean     DEFAULT false,
  approved_by    uuid        REFERENCES auth.users(id),
  approved_at    timestamptz,
  created_by     uuid        NOT NULL REFERENCES auth.users(id),
  created_at     timestamptz DEFAULT now(),
  updated_at     timestamptz DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.project_documents (
  id             uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  project_id     uuid        NOT NULL REFERENCES public.projects(id) ON DELETE CASCADE,
  title          text        NOT NULL,
  doc_type       text        NOT NULL CHECK (doc_type IN ('BOQ','Drawing','Report','Certificate','Photo','Permit','Other')),
  file_name      text        NOT NULL,
  file_path      text        NOT NULL,
  content_type   text,
  size_bytes     bigint,
  sha256_hash    text,        -- C-I-9: evidence integrity
  classification text        DEFAULT 'INTERNAL',
  revision       integer     DEFAULT 1,
  supersedes_id  uuid        REFERENCES public.project_documents(id),
  uploaded_by    uuid        NOT NULL REFERENCES auth.users(id),
  created_at     timestamptz DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.project_risk_flags (
  id             uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  project_id     uuid        NOT NULL REFERENCES public.projects(id) ON DELETE CASCADE,
  title          text        NOT NULL,
  severity       text        NOT NULL CHECK (severity IN ('CRITICAL','HIGH','MEDIUM','LOW')),
  status         text        NOT NULL DEFAULT 'open' CHECK (status IN ('open','resolved','monitoring')),
  description    text,
  reported_by    uuid        NOT NULL REFERENCES auth.users(id),
  reported_at    timestamptz DEFAULT now(),
  resolved_by    uuid        REFERENCES auth.users(id),
  resolved_at    timestamptz,
  created_at     timestamptz DEFAULT now(),
  updated_at     timestamptz DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.project_reviews (
  id             uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  project_id     uuid        NOT NULL REFERENCES public.projects(id) ON DELETE CASCADE,
  title          text        NOT NULL,
  body           text,
  priority       text        NOT NULL DEFAULT 'MEDIUM'
                             CHECK (priority IN ('URGENT','HIGH','MEDIUM','LOW')),
  status         text        NOT NULL DEFAULT 'pending'
                             CHECK (status IN ('pending','in_progress','resolved')),
  issued_by      uuid        NOT NULL REFERENCES auth.users(id),
  issued_at      timestamptz DEFAULT now(),
  resolved_by    uuid        REFERENCES auth.users(id),
  resolved_at    timestamptz,
  created_at     timestamptz DEFAULT now(),
  updated_at     timestamptz DEFAULT now()
);

-- ============================================================================
-- C-3: HAZARD / SAFETY MODULE
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.hazard_assessments (
  id                  uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  project_id          uuid        REFERENCES public.projects(id) ON DELETE SET NULL,
  project_name        text,
  project_code        text,
  directorate_code    text        NOT NULL,
  category            text        NOT NULL,
  hazard_title        text        NOT NULL,
  risk_level          text        NOT NULL DEFAULT 'LOW'
                                  CHECK (risk_level IN ('LOW','MODERATE','HIGH','CRITICAL')),
  compliance_status   text        NOT NULL DEFAULT 'under_review'
                                  CHECK (compliance_status IN ('compliant','partial','non_compliant','under_review')),
  workflow_status     text        NOT NULL DEFAULT 'open'
                                  CHECK (workflow_status IN ('open','investigating','action_required','escalated','resolved','closed')),
  observations        text,
  inspector_id        uuid        REFERENCES auth.users(id),
  inspector_name      text,
  classification      text        DEFAULT 'INTERNAL'
                                  CHECK (classification IN ('PUBLIC','INTERNAL','RESTRICTED','CONFIDENTIAL','SECRET','TOP_SECRET')),
  created_by          uuid        NOT NULL REFERENCES auth.users(id),
  updated_by          uuid        REFERENCES auth.users(id),
  created_at          timestamptz DEFAULT now(),
  updated_at          timestamptz DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.hazard_check_items (
  id             uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  assessment_id  uuid        NOT NULL REFERENCES public.hazard_assessments(id) ON DELETE CASCADE,
  prompt         text        NOT NULL,
  compliant      boolean,
  notes          text,
  display_order  integer     DEFAULT 0,
  checked_by     uuid        REFERENCES auth.users(id),
  checked_at     timestamptz,
  created_at     timestamptz DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.hazard_corrective_actions (
  id                    uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  assessment_id         uuid        NOT NULL REFERENCES public.hazard_assessments(id) ON DELETE CASCADE,
  recommendation        text        NOT NULL,
  department            text,
  urgency               text        NOT NULL DEFAULT 'MEDIUM'
                                    CHECK (urgency IN ('IMMEDIATE','HIGH','MEDIUM','LOW')),
  due_date              date,
  status                text        NOT NULL DEFAULT 'pending'
                                    CHECK (status IN ('pending','in_progress','resolved')),
  assigned_to           uuid        REFERENCES auth.users(id),
  -- C-9 verification fields
  completed_by          uuid        REFERENCES auth.users(id),
  completed_at          timestamptz,
  verification_evidence text,
  verified_by           uuid        REFERENCES auth.users(id),
  verified_at           timestamptz,
  verification_notes    text,
  created_by            uuid        NOT NULL REFERENCES auth.users(id),
  created_at            timestamptz DEFAULT now(),
  updated_at            timestamptz DEFAULT now(),
  CONSTRAINT no_close_without_verifier
    CHECK (status <> 'resolved' OR verified_by IS NOT NULL)
);

CREATE TABLE IF NOT EXISTS public.hazard_evidence (
  id             uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  assessment_id  uuid        NOT NULL REFERENCES public.hazard_assessments(id) ON DELETE CASCADE,
  file_name      text        NOT NULL,
  file_path      text        NOT NULL,
  content_type   text,
  size_bytes     bigint,
  sha256_hash    text        NOT NULL, -- C-I-9: evidence integrity hash
  classification text        DEFAULT 'INTERNAL',
  uploaded_by    uuid        NOT NULL REFERENCES auth.users(id),
  created_at     timestamptz DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.hazard_escalations (
  id                  uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  assessment_id       uuid        NOT NULL REFERENCES public.hazard_assessments(id) ON DELETE CASCADE,
  escalated_by        uuid        NOT NULL REFERENCES auth.users(id),
  escalated_to_role   text        NOT NULL,
  reason              text        NOT NULL,
  resolved_by         uuid        REFERENCES auth.users(id),
  resolved_at         timestamptz,
  resolution_notes    text,
  created_at          timestamptz DEFAULT now()
);

-- ============================================================================
-- C-4: WORKFLOW PERSISTENCE TABLES
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.workflow_instances (
  id               uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  definition_id    text        NOT NULL,
  entity_type      text        NOT NULL CHECK (entity_type IN ('inspection','report','hazard','registration','project')),
  entity_id        uuid        NOT NULL,
  status           text        NOT NULL DEFAULT 'running'
                               CHECK (status IN ('not_started','running','completed','cancelled','overdue')),
  current_step_id  text,
  metadata         jsonb,
  started_at       timestamptz DEFAULT now(),
  completed_at     timestamptz,
  created_by       uuid        NOT NULL REFERENCES auth.users(id),
  UNIQUE (definition_id, entity_id)  -- one active workflow per entity per definition
);

CREATE TABLE IF NOT EXISTS public.workflow_step_history (
  id             uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  instance_id    uuid        NOT NULL REFERENCES public.workflow_instances(id) ON DELETE CASCADE,
  step_id        text        NOT NULL,
  step_name      text        NOT NULL,
  assigned_role  text        NOT NULL,
  status         text        NOT NULL DEFAULT 'pending'
                             CHECK (status IN ('pending','in_progress','completed','skipped','overdue')),
  actor_id       uuid        REFERENCES auth.users(id),
  actor_role     text,
  notes          text,
  sla_due_at     timestamptz,
  started_at     timestamptz DEFAULT now(),
  completed_at   timestamptz
);

CREATE TABLE IF NOT EXISTS public.workflow_assignments (
  id               uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  instance_id      uuid        NOT NULL REFERENCES public.workflow_instances(id) ON DELETE CASCADE,
  step_id          text        NOT NULL,
  assigned_to_role text        NOT NULL,
  assigned_to_user uuid        REFERENCES auth.users(id),
  assigned_at      timestamptz DEFAULT now(),
  accepted_at      timestamptz,
  completed_at     timestamptz
);

CREATE TABLE IF NOT EXISTS public.workflow_escalations (
  id                     uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  instance_id            uuid        NOT NULL REFERENCES public.workflow_instances(id) ON DELETE CASCADE,
  step_id                text        NOT NULL,
  escalated_from_role    text        NOT NULL,
  escalated_to_role      text        NOT NULL,
  reason                 text,
  auto_escalated         boolean     DEFAULT false,
  created_at             timestamptz DEFAULT now(),
  resolved_at            timestamptz
);

CREATE TABLE IF NOT EXISTS public.workflow_comments (
  id            uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  instance_id   uuid        NOT NULL REFERENCES public.workflow_instances(id) ON DELETE CASCADE,
  step_id       text,
  actor_id      uuid        NOT NULL REFERENCES auth.users(id),
  actor_role    text,
  body          text        NOT NULL,
  created_at    timestamptz DEFAULT now()
);

-- ============================================================================
-- C-5: AUTOMATION TABLES
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.automation_rules (
  id           uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  rule_key     text        NOT NULL UNIQUE,
  name         text        NOT NULL,
  description  text,
  trigger_type text        NOT NULL CHECK (trigger_type IN ('schedule_hourly','schedule_daily','platform_event','threshold_check','on_startup')),
  category     text        NOT NULL CHECK (category IN ('compliance','safety','reporting','personnel','system')),
  enabled      boolean     NOT NULL DEFAULT true,
  priority     text        NOT NULL DEFAULT 'MEDIUM' CHECK (priority IN ('CRITICAL','HIGH','MEDIUM','LOW')),
  config       jsonb,
  last_run_at  timestamptz,
  run_count    integer     DEFAULT 0,
  created_at   timestamptz DEFAULT now(),
  updated_at   timestamptz DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.automation_executions (
  id           uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  rule_id      uuid        NOT NULL REFERENCES public.automation_rules(id) ON DELETE CASCADE,
  executed_at  timestamptz DEFAULT now(),
  trigger_type text,
  matched      boolean     DEFAULT false,
  actions_run  integer     DEFAULT 0,
  details      text,
  duration_ms  integer
);

CREATE TABLE IF NOT EXISTS public.automation_logs (
  id             uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  execution_id   uuid        NOT NULL REFERENCES public.automation_executions(id) ON DELETE CASCADE,
  level          text        NOT NULL DEFAULT 'info' CHECK (level IN ('debug','info','warn','error')),
  message        text        NOT NULL,
  metadata       jsonb,
  created_at     timestamptz DEFAULT now()
);

-- Seed built-in automation rules
INSERT INTO public.automation_rules (rule_key, name, description, trigger_type, category, priority, config)
VALUES
  ('overdue_inspections',      'Flag Overdue Inspections',             'Mark in-progress inspections overdue when past their expected completion date.',                    'schedule_daily',  'compliance', 'HIGH',     '{"overdueThresholdDays": 14}'::jsonb),
  ('overdue_corrective_actions','Flag Overdue Corrective Actions',     'Escalate corrective actions that have passed their due date without being resolved.',              'schedule_daily',  'safety',     'HIGH',     '{"escalateAfterDays": 3}'::jsonb),
  ('critical_hazard_escalation','Auto-Escalate Critical Hazards',      'Automatically escalate CRITICAL hazard assessments that remain open for more than 24 hours.',       'schedule_hourly', 'safety',     'CRITICAL',  '{"thresholdHours": 24}'::jsonb),
  ('unreviewed_submissions',    'Alert on Unreviewed Submissions',      'Notify admins of inspection submissions that have been awaiting review for more than 72 hours.',   'schedule_daily',  'compliance', 'MEDIUM',   '{"thresholdHours": 72}'::jsonb),
  ('sla_breach_escalation',     'Workflow SLA Breach Escalation',       'Escalate workflow steps that have exceeded their SLA timer.',                                       'schedule_hourly', 'compliance', 'HIGH',     '{"checkIntervalMinutes": 60}'::jsonb),
  ('inactive_user_audit',       'Inactive User Audit',                  'Flag user accounts inactive for more than 90 days for administrative review.',                     'schedule_daily',  'personnel',  'LOW',      '{"inactiveDays": 90}'::jsonb)
ON CONFLICT (rule_key) DO NOTHING;

-- ============================================================================
-- C-1: NOTIFICATIONS TABLE (replaces MOCK_NOTIFICATIONS)
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.notifications (
  id             uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  recipient_id   uuid        NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  type           text        NOT NULL DEFAULT 'info'
                             CHECK (type IN ('alert','info','warning','success')),
  title          text        NOT NULL,
  body           text        NOT NULL,
  entity_type    text,
  entity_id      uuid,
  priority       text        DEFAULT 'MEDIUM' CHECK (priority IN ('CRITICAL','HIGH','MEDIUM','LOW')),
  read           boolean     NOT NULL DEFAULT false,
  read_at        timestamptz,
  created_at     timestamptz DEFAULT now()
);

-- ============================================================================
-- C-1: REPORTS TABLE (replaces MOCK_REPORTS)
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.reports (
  id                uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  type              text        NOT NULL,
  title             text        NOT NULL,
  project_id        uuid        REFERENCES public.projects(id) ON DELETE SET NULL,
  project_name      text,
  project_code      text,
  directorate_code  text        NOT NULL,
  classification    text        NOT NULL DEFAULT 'UNCLASSIFIED'
                                CHECK (classification IN ('UNCLASSIFIED','RESTRICTED','CONFIDENTIAL','SECRET','TOP_SECRET')),
  status            text        NOT NULL DEFAULT 'draft'
                                CHECK (status IN ('draft','pending_review','approved','rejected','archived')),
  executive_summary text,
  safety_findings   text[],
  recommendations   text[],
  generated_by      uuid        NOT NULL REFERENCES auth.users(id),
  generated_by_name text,
  approved_by       uuid        REFERENCES auth.users(id),
  approved_by_name  text,
  approved_at       timestamptz,
  created_at        timestamptz DEFAULT now(),
  updated_at        timestamptz DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.report_findings (
  id              uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  report_id       uuid        NOT NULL REFERENCES public.reports(id) ON DELETE CASCADE,
  category        text        NOT NULL,
  description     text        NOT NULL,
  severity        text        NOT NULL CHECK (severity IN ('CRITICAL','HIGH','MEDIUM','LOW')),
  recommendation  text,
  display_order   integer     DEFAULT 0,
  created_at      timestamptz DEFAULT now()
);

-- ============================================================================
-- C-8: EXTEND inspection_responses (respondent chain of custody)
-- ============================================================================

ALTER TABLE public.inspection_responses
  ADD COLUMN IF NOT EXISTS responded_by      uuid        REFERENCES auth.users(id),
  ADD COLUMN IF NOT EXISTS responded_at      timestamptz,
  ADD COLUMN IF NOT EXISTS response_version  integer     DEFAULT 1,
  ADD COLUMN IF NOT EXISTS device_info       text,
  ADD COLUMN IF NOT EXISTS submission_source text        DEFAULT 'web';

-- Backfill responded_at for existing rows to match created_at
UPDATE public.inspection_responses
SET responded_at = created_at
WHERE responded_at IS NULL;

-- ============================================================================
-- C-9: EXTEND corrective_actions (verification workflow)
-- ============================================================================

ALTER TABLE public.corrective_actions
  ADD COLUMN IF NOT EXISTS completed_by          uuid        REFERENCES auth.users(id),
  ADD COLUMN IF NOT EXISTS completed_at          timestamptz,
  ADD COLUMN IF NOT EXISTS verification_evidence text,
  ADD COLUMN IF NOT EXISTS verified_by           uuid        REFERENCES auth.users(id),
  ADD COLUMN IF NOT EXISTS verified_at           timestamptz,
  ADD COLUMN IF NOT EXISTS verification_notes    text;

-- Enforce: a corrective action cannot be 'closed' without verified_by being set.
-- We add the constraint conditionally to avoid breaking existing data.
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'ca_closed_requires_verifier' AND conrelid = 'public.corrective_actions'::regclass
  ) THEN
    ALTER TABLE public.corrective_actions
      ADD CONSTRAINT ca_closed_requires_verifier
      CHECK (status <> 'closed' OR verified_by IS NOT NULL);
  END IF;
END;
$$;

-- ============================================================================
-- C-10: OTP RATE LIMITING — server-side enforcement
-- ============================================================================

-- Server-side rate limit tracking (replaces client-only rateLimiter.ts)
CREATE TABLE IF NOT EXISTS public.otp_rate_limits (
  key           text        PRIMARY KEY,
  hit_count     integer     NOT NULL DEFAULT 0,
  window_start  timestamptz NOT NULL DEFAULT now(),
  locked_until  timestamptz,
  updated_at    timestamptz DEFAULT now()
);

-- Extend password_reset_tokens with abuse-detection fields
-- The table may not exist (it is referenced in API code but not in the visible migrations).
-- We create it here if absent, and add columns if it already exists.
CREATE TABLE IF NOT EXISTS public.password_reset_tokens (
  id             uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id        uuid        NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  token_hash     text        NOT NULL,
  phone_number   text,
  expires_at     timestamptz NOT NULL,
  used_at        timestamptz,
  attempt_count  integer     NOT NULL DEFAULT 0,
  request_ip     inet,
  request_device text,
  locked_until   timestamptz,
  created_at     timestamptz DEFAULT now()
);

-- Add columns to existing table if they were missing
ALTER TABLE public.password_reset_tokens
  ADD COLUMN IF NOT EXISTS attempt_count  integer     DEFAULT 0,
  ADD COLUMN IF NOT EXISTS request_ip     inet,
  ADD COLUMN IF NOT EXISTS request_device text,
  ADD COLUMN IF NOT EXISTS locked_until   timestamptz;

-- RLS on OTP tables (service-role only — no public access)
ALTER TABLE public.password_reset_tokens ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.otp_rate_limits       ENABLE ROW LEVEL SECURITY;

-- No public-facing policies; edge functions use service_role which bypasses RLS.

-- ============================================================================
-- INDEXES
-- ============================================================================

CREATE INDEX IF NOT EXISTS idx_projects_directorate     ON public.projects(directorate_code);
CREATE INDEX IF NOT EXISTS idx_projects_status          ON public.projects(status);
CREATE INDEX IF NOT EXISTS idx_projects_created_by      ON public.projects(created_by);
CREATE INDEX IF NOT EXISTS idx_project_milestones_proj  ON public.project_milestones(project_id);
CREATE INDEX IF NOT EXISTS idx_project_docs_proj        ON public.project_documents(project_id);
CREATE INDEX IF NOT EXISTS idx_project_risks_proj       ON public.project_risk_flags(project_id);
CREATE INDEX IF NOT EXISTS idx_project_reviews_proj     ON public.project_reviews(project_id);

CREATE INDEX IF NOT EXISTS idx_hazards_directorate      ON public.hazard_assessments(directorate_code);
CREATE INDEX IF NOT EXISTS idx_hazards_status           ON public.hazard_assessments(workflow_status);
CREATE INDEX IF NOT EXISTS idx_hazards_risk             ON public.hazard_assessments(risk_level);
CREATE INDEX IF NOT EXISTS idx_hazards_project          ON public.hazard_assessments(project_id);
CREATE INDEX IF NOT EXISTS idx_hazard_items_assessment  ON public.hazard_check_items(assessment_id);
CREATE INDEX IF NOT EXISTS idx_hazard_ca_assessment     ON public.hazard_corrective_actions(assessment_id);

CREATE INDEX IF NOT EXISTS idx_workflow_entity          ON public.workflow_instances(entity_type, entity_id);
CREATE INDEX IF NOT EXISTS idx_workflow_status          ON public.workflow_instances(status);
CREATE INDEX IF NOT EXISTS idx_workflow_steps_inst      ON public.workflow_step_history(instance_id);

CREATE INDEX IF NOT EXISTS idx_notifications_recipient  ON public.notifications(recipient_id);
CREATE INDEX IF NOT EXISTS idx_notifications_unread     ON public.notifications(recipient_id, read) WHERE read = false;

CREATE INDEX IF NOT EXISTS idx_reports_directorate      ON public.reports(directorate_code);
CREATE INDEX IF NOT EXISTS idx_reports_status           ON public.reports(status);
CREATE INDEX IF NOT EXISTS idx_report_findings_report   ON public.report_findings(report_id);

CREATE INDEX IF NOT EXISTS idx_automation_execs_rule    ON public.automation_executions(rule_id);

-- ============================================================================
-- TRIGGERS: auto-update updated_at
-- ============================================================================

DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'trg_projects_updated_at') THEN
    CREATE TRIGGER trg_projects_updated_at BEFORE UPDATE ON public.projects
      FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
  END IF;
END $$;

DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'trg_project_milestones_updated_at') THEN
    CREATE TRIGGER trg_project_milestones_updated_at BEFORE UPDATE ON public.project_milestones
      FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
  END IF;
END $$;

DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'trg_hazard_assessments_updated_at') THEN
    CREATE TRIGGER trg_hazard_assessments_updated_at BEFORE UPDATE ON public.hazard_assessments
      FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
  END IF;
END $$;

DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'trg_hazard_ca_updated_at') THEN
    CREATE TRIGGER trg_hazard_ca_updated_at BEFORE UPDATE ON public.hazard_corrective_actions
      FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
  END IF;
END $$;

DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'trg_reports_updated_at') THEN
    CREATE TRIGGER trg_reports_updated_at BEFORE UPDATE ON public.reports
      FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
  END IF;
END $$;

DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'trg_automation_rules_updated_at') THEN
    CREATE TRIGGER trg_automation_rules_updated_at BEFORE UPDATE ON public.automation_rules
      FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
  END IF;
END $$;

-- ============================================================================
-- C-7: ROW LEVEL SECURITY — ALL TABLES
-- ============================================================================

ALTER TABLE public.projects                   ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.project_milestones         ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.project_budget_items       ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.project_documents          ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.project_risk_flags         ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.project_reviews            ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.hazard_assessments         ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.hazard_check_items         ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.hazard_corrective_actions  ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.hazard_evidence            ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.hazard_escalations         ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.workflow_instances         ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.workflow_step_history      ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.workflow_assignments       ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.workflow_escalations       ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.workflow_comments          ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.automation_rules           ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.automation_executions      ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.automation_logs            ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications              ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reports                    ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.report_findings            ENABLE ROW LEVEL SECURITY;

-- ---------------------------------------------------------------------------
-- PROJECTS RLS
-- ---------------------------------------------------------------------------
-- Directorate members and admins can read projects in their directorate
CREATE POLICY projects_read ON public.projects FOR SELECT USING (
  public.is_admin_or_above()
  OR directorate_code = public.my_directorate()
  OR created_by = auth.uid()
);

CREATE POLICY projects_insert ON public.projects FOR INSERT WITH CHECK (
  public.my_role_code() IN ('platform_owner','super_admin','director','commander','admin','engineering_officer')
  AND auth.uid() = created_by
);

CREATE POLICY projects_update ON public.projects FOR UPDATE USING (
  public.is_admin_or_above()
  OR (directorate_code = public.my_directorate()
      AND public.my_role_code() IN ('engineering_officer','inspection_officer','safety_officer'))
);

CREATE POLICY projects_delete ON public.projects FOR DELETE USING (
  public.is_admin_or_above()
);

-- Project sub-tables inherit parent project scoping
CREATE POLICY project_milestones_read ON public.project_milestones FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.projects p WHERE p.id = project_id
    AND (p.directorate_code = public.my_directorate() OR public.is_admin_or_above() OR p.created_by = auth.uid()))
);
CREATE POLICY project_milestones_write ON public.project_milestones FOR ALL USING (
  EXISTS (SELECT 1 FROM public.projects p WHERE p.id = project_id
    AND (p.directorate_code = public.my_directorate() OR public.is_admin_or_above()))
);

CREATE POLICY project_budget_items_read ON public.project_budget_items FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.projects p WHERE p.id = project_id
    AND (p.directorate_code = public.my_directorate() OR public.is_admin_or_above()))
);
CREATE POLICY project_budget_items_write ON public.project_budget_items FOR ALL USING (
  EXISTS (SELECT 1 FROM public.projects p WHERE p.id = project_id
    AND (public.is_admin_or_above()
         OR (p.directorate_code = public.my_directorate()
             AND public.my_role_code() IN ('engineering_officer','admin'))))
);

CREATE POLICY project_documents_read ON public.project_documents FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.projects p WHERE p.id = project_id
    AND (p.directorate_code = public.my_directorate() OR public.is_admin_or_above()))
  AND (classification = 'PUBLIC' OR classification = 'INTERNAL'
       OR (classification = 'RESTRICTED'    AND public.my_clearance() >= 3)
       OR (classification = 'CONFIDENTIAL'  AND public.my_clearance() >= 4)
       OR (classification = 'SECRET'        AND public.my_clearance() >= 5)
       OR (classification = 'TOP_SECRET'    AND public.my_clearance() >= 6))
);
CREATE POLICY project_documents_insert ON public.project_documents FOR INSERT WITH CHECK (
  EXISTS (SELECT 1 FROM public.projects p WHERE p.id = project_id
    AND (p.directorate_code = public.my_directorate() OR public.is_admin_or_above()))
);

CREATE POLICY project_risk_flags_read ON public.project_risk_flags FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.projects p WHERE p.id = project_id
    AND (p.directorate_code = public.my_directorate() OR public.is_admin_or_above() OR p.created_by = auth.uid()))
);
CREATE POLICY project_risk_flags_write ON public.project_risk_flags FOR ALL USING (
  EXISTS (SELECT 1 FROM public.projects p WHERE p.id = project_id
    AND (p.directorate_code = public.my_directorate() OR public.is_admin_or_above()))
);

CREATE POLICY project_reviews_read ON public.project_reviews FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.projects p WHERE p.id = project_id
    AND (p.directorate_code = public.my_directorate() OR public.is_admin_or_above()))
);
CREATE POLICY project_reviews_write ON public.project_reviews FOR ALL USING (
  EXISTS (SELECT 1 FROM public.projects p WHERE p.id = project_id
    AND (p.directorate_code = public.my_directorate() OR public.is_admin_or_above()))
);

-- ---------------------------------------------------------------------------
-- HAZARD ASSESSMENTS RLS
-- ---------------------------------------------------------------------------
CREATE POLICY hazards_read ON public.hazard_assessments FOR SELECT USING (
  public.is_admin_or_above()
  OR directorate_code = public.my_directorate()
  OR created_by = auth.uid()
);

CREATE POLICY hazards_insert ON public.hazard_assessments FOR INSERT WITH CHECK (
  public.my_role_code() IN ('platform_owner','super_admin','director','commander','admin','safety_officer','inspection_officer')
  AND auth.uid() = created_by
);

CREATE POLICY hazards_update ON public.hazard_assessments FOR UPDATE USING (
  public.is_admin_or_above()
  OR (directorate_code = public.my_directorate()
      AND public.my_role_code() IN ('safety_officer','inspection_officer'))
  OR created_by = auth.uid()
);

CREATE POLICY hazards_delete ON public.hazard_assessments FOR DELETE USING (
  public.is_admin_or_above()
);

-- Hazard sub-tables
CREATE POLICY hazard_items_read ON public.hazard_check_items FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.hazard_assessments h WHERE h.id = assessment_id
    AND (h.directorate_code = public.my_directorate() OR public.is_admin_or_above() OR h.created_by = auth.uid()))
);
CREATE POLICY hazard_items_write ON public.hazard_check_items FOR ALL USING (
  EXISTS (SELECT 1 FROM public.hazard_assessments h WHERE h.id = assessment_id
    AND (h.directorate_code = public.my_directorate() OR public.is_admin_or_above() OR h.created_by = auth.uid()))
);

CREATE POLICY hazard_ca_read ON public.hazard_corrective_actions FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.hazard_assessments h WHERE h.id = assessment_id
    AND (h.directorate_code = public.my_directorate() OR public.is_admin_or_above() OR h.created_by = auth.uid()))
);
CREATE POLICY hazard_ca_write ON public.hazard_corrective_actions FOR ALL USING (
  EXISTS (SELECT 1 FROM public.hazard_assessments h WHERE h.id = assessment_id
    AND (h.directorate_code = public.my_directorate() OR public.is_admin_or_above()))
);

CREATE POLICY hazard_evidence_read ON public.hazard_evidence FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.hazard_assessments h WHERE h.id = assessment_id
    AND (h.directorate_code = public.my_directorate() OR public.is_admin_or_above()))
);
CREATE POLICY hazard_evidence_insert ON public.hazard_evidence FOR INSERT WITH CHECK (
  EXISTS (SELECT 1 FROM public.hazard_assessments h WHERE h.id = assessment_id
    AND (h.directorate_code = public.my_directorate() OR public.is_admin_or_above() OR h.created_by = auth.uid()))
);

CREATE POLICY hazard_escalations_read ON public.hazard_escalations FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.hazard_assessments h WHERE h.id = assessment_id
    AND (h.directorate_code = public.my_directorate() OR public.is_admin_or_above()))
);
CREATE POLICY hazard_escalations_write ON public.hazard_escalations FOR ALL USING (
  public.is_admin_or_above()
  OR EXISTS (SELECT 1 FROM public.hazard_assessments h WHERE h.id = assessment_id
    AND h.directorate_code = public.my_directorate()
    AND public.my_role_code() IN ('safety_officer','commander','director'))
);

-- ---------------------------------------------------------------------------
-- WORKFLOW RLS
-- ---------------------------------------------------------------------------
CREATE POLICY wf_instances_read ON public.workflow_instances FOR SELECT USING (
  public.is_admin_or_above()
  OR created_by = auth.uid()
  OR EXISTS (
    SELECT 1 FROM public.workflow_assignments wa
    WHERE wa.instance_id = id AND wa.assigned_to_user = auth.uid()
  )
);
CREATE POLICY wf_instances_write ON public.workflow_instances FOR ALL USING (
  public.is_admin_or_above() OR created_by = auth.uid()
);

CREATE POLICY wf_steps_read ON public.workflow_step_history FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.workflow_instances wi WHERE wi.id = instance_id
    AND (wi.created_by = auth.uid() OR public.is_admin_or_above()))
);
CREATE POLICY wf_steps_write ON public.workflow_step_history FOR ALL USING (
  EXISTS (SELECT 1 FROM public.workflow_instances wi WHERE wi.id = instance_id
    AND (wi.created_by = auth.uid() OR public.is_admin_or_above()))
);

CREATE POLICY wf_assignments_read ON public.workflow_assignments FOR SELECT USING (
  assigned_to_user = auth.uid() OR public.is_admin_or_above()
);
CREATE POLICY wf_assignments_write ON public.workflow_assignments FOR ALL USING (
  public.is_admin_or_above()
);

CREATE POLICY wf_escalations_read ON public.workflow_escalations FOR SELECT USING (
  public.is_admin_or_above()
);
CREATE POLICY wf_escalations_write ON public.workflow_escalations FOR ALL USING (
  public.is_admin_or_above()
);

CREATE POLICY wf_comments_read ON public.workflow_comments FOR SELECT USING (
  actor_id = auth.uid() OR public.is_admin_or_above()
  OR EXISTS (SELECT 1 FROM public.workflow_instances wi WHERE wi.id = instance_id
    AND wi.created_by = auth.uid())
);
CREATE POLICY wf_comments_insert ON public.workflow_comments FOR INSERT WITH CHECK (
  auth.uid() = actor_id
);

-- ---------------------------------------------------------------------------
-- AUTOMATION RLS (read: admin+; write: platform_owner only)
-- ---------------------------------------------------------------------------
CREATE POLICY automation_rules_read ON public.automation_rules FOR SELECT USING (
  public.is_admin_or_above()
);
CREATE POLICY automation_rules_write ON public.automation_rules FOR ALL USING (
  EXISTS (SELECT 1 FROM public.user_profiles WHERE id = auth.uid() AND is_platform_owner = true)
);

CREATE POLICY automation_execs_read ON public.automation_executions FOR SELECT USING (
  public.is_admin_or_above()
);
CREATE POLICY automation_logs_read ON public.automation_logs FOR SELECT USING (
  public.is_admin_or_above()
);

-- ---------------------------------------------------------------------------
-- NOTIFICATIONS RLS (users see only their own)
-- ---------------------------------------------------------------------------
CREATE POLICY notifications_read ON public.notifications FOR SELECT USING (
  recipient_id = auth.uid() OR public.is_admin_or_above()
);
CREATE POLICY notifications_update ON public.notifications FOR UPDATE USING (
  recipient_id = auth.uid()
);
-- Inserts via service_role (automation runner) only — no client insert policy

-- ---------------------------------------------------------------------------
-- REPORTS RLS (clearance-aware)
-- ---------------------------------------------------------------------------
CREATE POLICY reports_read ON public.reports FOR SELECT USING (
  (public.is_admin_or_above() OR directorate_code = public.my_directorate() OR generated_by = auth.uid())
  AND (
    classification = 'UNCLASSIFIED'
    OR (classification = 'RESTRICTED'   AND public.my_clearance() >= 3)
    OR (classification = 'CONFIDENTIAL' AND public.my_clearance() >= 4)
    OR (classification = 'SECRET'       AND public.my_clearance() >= 5)
    OR (classification = 'TOP_SECRET'   AND public.my_clearance() >= 6)
  )
);

CREATE POLICY reports_insert ON public.reports FOR INSERT WITH CHECK (
  auth.uid() = generated_by
  AND public.my_role_code() IN ('platform_owner','super_admin','director','commander','admin',
                                 'engineering_officer','safety_officer','inspection_officer','auditor')
);

CREATE POLICY reports_update ON public.reports FOR UPDATE USING (
  public.is_admin_or_above()
  OR (generated_by = auth.uid() AND status = 'draft')
);

CREATE POLICY report_findings_read ON public.report_findings FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.reports r WHERE r.id = report_id
    AND (r.directorate_code = public.my_directorate() OR public.is_admin_or_above() OR r.generated_by = auth.uid()))
);
CREATE POLICY report_findings_write ON public.report_findings FOR ALL USING (
  EXISTS (SELECT 1 FROM public.reports r WHERE r.id = report_id
    AND (public.is_admin_or_above() OR (r.generated_by = auth.uid() AND r.status = 'draft')))
);

-- ---------------------------------------------------------------------------
-- C-7: HARDEN EXISTING inspection_responses WITH clearance-aware policy
-- ---------------------------------------------------------------------------
-- Drop the overly broad existing policy and replace with clearance-gated one
DROP POLICY IF EXISTS inspection_responses_read ON public.inspection_responses;
CREATE POLICY inspection_responses_read ON public.inspection_responses FOR SELECT USING (
  EXISTS (
    SELECT 1 FROM public.inspections i
    WHERE i.id = inspection_id
    AND (
      i.created_by = auth.uid()
      OR i.directorate_code = public.my_directorate()
      OR public.is_admin_or_above()
    )
  )
);

-- Enforce respondent attribution on insert
DROP POLICY IF EXISTS inspection_responses_insert ON public.inspection_responses;
CREATE POLICY inspection_responses_insert ON public.inspection_responses FOR INSERT WITH CHECK (
  responded_by = auth.uid()
  AND EXISTS (
    SELECT 1 FROM public.inspections i
    WHERE i.id = inspection_id AND i.created_by = auth.uid()
  )
);

-- C-9: Enforce verification on corrective action close
DROP POLICY IF EXISTS corrective_actions_insert ON public.corrective_actions;
CREATE POLICY corrective_actions_insert ON public.corrective_actions FOR INSERT WITH CHECK (
  EXISTS (
    SELECT 1 FROM public.inspections i
    WHERE i.id = inspection_id AND i.created_by = auth.uid()
  )
);

CREATE POLICY corrective_actions_update ON public.corrective_actions FOR UPDATE USING (
  EXISTS (
    SELECT 1 FROM public.inspections i
    WHERE i.id = inspection_id
    AND (i.created_by = auth.uid() OR public.is_admin_or_above())
  )
) WITH CHECK (
  -- Closing requires verified_by
  (status <> 'closed' OR verified_by IS NOT NULL)
);


-- >>>>>>>>>> 20260531000001_important_findings.sql
-- =============================================================================
-- DDSE Important Findings Migration
-- Covers I-1 through I-15 from the pre-production review.
-- Run after 20260530000001_production_remediation.sql
-- =============================================================================

-- ============================================================================
-- I-1: ORGANIZATIONAL HIERARCHY TABLES
-- directorates → formations → units (with commander scoping)
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.directorates (
  code             text        PRIMARY KEY,
  name             text        NOT NULL,
  short_name       text,
  commander_id     uuid        REFERENCES auth.users(id),
  classification   text        DEFAULT 'INTERNAL',
  status           text        NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'inactive')),
  created_at       timestamptz DEFAULT now(),
  updated_at       timestamptz DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.formations (
  id               uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  directorate_code text        NOT NULL REFERENCES public.directorates(code) ON DELETE CASCADE,
  code             text        NOT NULL,
  name             text        NOT NULL,
  commander_id     uuid        REFERENCES auth.users(id),
  location         text,
  status           text        NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'inactive')),
  created_at       timestamptz DEFAULT now(),
  updated_at       timestamptz DEFAULT now(),
  UNIQUE (directorate_code, code)
);

CREATE TABLE IF NOT EXISTS public.units (
  id               uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  formation_id     uuid        NOT NULL REFERENCES public.formations(id) ON DELETE CASCADE,
  code             text        NOT NULL,
  name             text        NOT NULL,
  commander_id     uuid        REFERENCES auth.users(id),
  location         text,
  status           text        NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'inactive', 'deployed')),
  created_at       timestamptz DEFAULT now(),
  updated_at       timestamptz DEFAULT now(),
  UNIQUE (formation_id, code)
);

-- Add FK on inspections to link to org hierarchy (soft FK for backward compat)
ALTER TABLE public.inspections ADD COLUMN IF NOT EXISTS unit_id uuid REFERENCES public.units(id);

-- Helper: resolve commander chain for a unit (returns unit, formation, and directorate commander IDs)
CREATE OR REPLACE FUNCTION public.get_unit_commanders(p_unit_id uuid)
RETURNS TABLE (commander_id uuid, level text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT u.commander_id, 'unit'::text FROM public.units u WHERE u.id = p_unit_id AND u.commander_id IS NOT NULL
  UNION ALL
  SELECT f.commander_id, 'formation'::text FROM public.units u JOIN public.formations f ON f.id = u.formation_id WHERE u.id = p_unit_id AND f.commander_id IS NOT NULL
  UNION ALL
  SELECT d.commander_id, 'directorate'::text FROM public.units u JOIN public.formations f ON f.id = u.formation_id JOIN public.directorates d ON d.code = f.directorate_code WHERE u.id = p_unit_id AND d.commander_id IS NOT NULL;
$$;

-- RLS on org tables (readable by authenticated, writable by admins/directors)
ALTER TABLE public.directorates ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.formations   ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.units        ENABLE ROW LEVEL SECURITY;

CREATE POLICY directorates_read  ON public.directorates FOR SELECT USING (auth.uid() IS NOT NULL);
CREATE POLICY directorates_write ON public.directorates FOR ALL   USING (public.is_admin_or_above());

CREATE POLICY formations_read    ON public.formations   FOR SELECT USING (auth.uid() IS NOT NULL);
CREATE POLICY formations_write   ON public.formations   FOR ALL   USING (public.is_admin_or_above());

CREATE POLICY units_read         ON public.units        FOR SELECT USING (auth.uid() IS NOT NULL);
CREATE POLICY units_write        ON public.units        FOR ALL   USING (public.is_admin_or_above());

-- Tighten inspection insert: officer can only create for units in their directorate
DROP POLICY IF EXISTS inspections_insert ON public.inspections;
CREATE POLICY inspections_insert ON public.inspections FOR INSERT WITH CHECK (
  auth.uid() = created_by AND (
    -- No unit specified (legacy / open)
    unit_id IS NULL
    -- Or unit belongs to user's directorate
    OR EXISTS (
      SELECT 1 FROM public.units u
      JOIN public.formations f ON f.id = u.formation_id
      WHERE u.id = unit_id AND f.directorate_code = public.my_directorate()
    )
    -- Or admin/director can assign any unit
    OR public.is_admin_or_above()
  )
);

-- Seed canonical directorate codes (idempotent)
INSERT INTO public.directorates (code, name, short_name) VALUES
  ('DESE', 'Directorate of Engineering Services and Equipment', 'DESE'),
  ('DEME', 'Directorate of Electrical and Mechanical Engineering', 'DEME'),
  ('DSA',  'Directorate of Supply and Administration', 'DSA'),
  ('DSIG', 'Directorate of Signal', 'DSIG')
ON CONFLICT (code) DO NOTHING;

-- ============================================================================
-- I-2: BOQ (BILL OF QUANTITIES) MODULE
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.boq_submissions (
  id               uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  project_id       uuid        NOT NULL REFERENCES public.projects(id) ON DELETE CASCADE,
  title            text        NOT NULL,
  status           text        NOT NULL DEFAULT 'draft'
                               CHECK (status IN ('draft','submitted','under_review','approved','rejected','superseded')),
  revision         integer     NOT NULL DEFAULT 1,
  currency         text        NOT NULL DEFAULT 'NGN',
  total_amount     numeric(15,2) GENERATED ALWAYS AS (0) STORED, -- overridden by trigger
  approved_total   numeric(15,2),
  contractor_id    uuid, -- FK added below, after public.contractors is created (I-3)
  submitted_by     uuid        NOT NULL REFERENCES auth.users(id),
  reviewed_by      uuid        REFERENCES auth.users(id),
  approved_by      uuid        REFERENCES auth.users(id),
  approved_at      timestamptz,
  notes            text,
  created_at       timestamptz DEFAULT now(),
  updated_at       timestamptz DEFAULT now()
);

-- Drop the generated column so we can make it a real column
ALTER TABLE public.boq_submissions DROP COLUMN IF EXISTS total_amount;
ALTER TABLE public.boq_submissions ADD COLUMN IF NOT EXISTS total_amount numeric(15,2) DEFAULT 0;

CREATE TABLE IF NOT EXISTS public.boq_items (
  id               uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  submission_id    uuid        NOT NULL REFERENCES public.boq_submissions(id) ON DELETE CASCADE,
  section          text        NOT NULL DEFAULT 'General',
  item_number      text,
  description      text        NOT NULL,
  unit             text,
  quantity         numeric(12,3),
  unit_rate_ngn    numeric(12,2),
  total_ngn        numeric(15,2) NOT NULL DEFAULT 0,
  notes            text,
  display_order    integer     DEFAULT 0,
  created_at       timestamptz DEFAULT now()
);

ALTER TABLE public.boq_submissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.boq_items       ENABLE ROW LEVEL SECURITY;

CREATE POLICY boq_submissions_read  ON public.boq_submissions FOR SELECT USING (
  public.is_admin_or_above() OR submitted_by = auth.uid()
  OR EXISTS (SELECT 1 FROM public.projects p WHERE p.id = project_id AND p.directorate_code = public.my_directorate())
);
CREATE POLICY boq_submissions_write ON public.boq_submissions FOR ALL USING (
  public.is_admin_or_above() OR submitted_by = auth.uid()
);

CREATE POLICY boq_items_read  ON public.boq_items FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.boq_submissions s WHERE s.id = submission_id
    AND (s.submitted_by = auth.uid() OR public.is_admin_or_above()
         OR EXISTS (SELECT 1 FROM public.projects p WHERE p.id = s.project_id AND p.directorate_code = public.my_directorate())))
);
CREATE POLICY boq_items_write ON public.boq_items FOR ALL USING (
  EXISTS (SELECT 1 FROM public.boq_submissions s WHERE s.id = submission_id
    AND (s.submitted_by = auth.uid() OR public.is_admin_or_above()))
);

-- ============================================================================
-- I-3: CONTRACTOR / VENDOR REGISTRY
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.contractors (
  id                   uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  name                 text        NOT NULL,
  registration_number  text        UNIQUE,
  type                 text        NOT NULL DEFAULT 'Construction'
                                   CHECK (type IN ('Construction','Electrical','Mechanical','IT','Logistics','Consulting','Other')),
  contact_person       text,
  phone                text,
  email                text,
  address              text,
  status               text        NOT NULL DEFAULT 'active'
                                   CHECK (status IN ('active','inactive','blacklisted','under_review')),
  performance_score    numeric(4,1) CHECK (performance_score >= 0 AND performance_score <= 100),
  total_contracts      integer     DEFAULT 0,
  total_value_ngn      numeric(18,2) DEFAULT 0,
  created_by           uuid        NOT NULL REFERENCES auth.users(id),
  created_at           timestamptz DEFAULT now(),
  updated_at           timestamptz DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.contractor_evaluations (
  id                   uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  contractor_id        uuid        NOT NULL REFERENCES public.contractors(id) ON DELETE CASCADE,
  project_id           uuid        REFERENCES public.projects(id) ON DELETE SET NULL,
  evaluation_period    text        NOT NULL,   -- e.g. "Q3 2025"
  overall_score        numeric(4,1) NOT NULL CHECK (overall_score >= 0 AND overall_score <= 100),
  programme_score      numeric(4,1),
  quality_score        numeric(4,1),
  safety_score         numeric(4,1),
  financial_score      numeric(4,1),
  notes                text,
  evaluated_by         uuid        NOT NULL REFERENCES auth.users(id),
  created_at           timestamptz DEFAULT now()
);

ALTER TABLE public.contractors            ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.contractor_evaluations ENABLE ROW LEVEL SECURITY;

CREATE POLICY contractors_read  ON public.contractors FOR SELECT USING (auth.uid() IS NOT NULL);
CREATE POLICY contractors_write ON public.contractors FOR ALL USING (
  public.my_role_code() IN ('platform_owner','super_admin','director','admin','engineering_officer')
);

CREATE POLICY contractor_evals_read  ON public.contractor_evaluations FOR SELECT USING (auth.uid() IS NOT NULL);
CREATE POLICY contractor_evals_write ON public.contractor_evaluations FOR ALL USING (
  public.my_role_code() IN ('platform_owner','super_admin','director','admin','engineering_officer')
);

-- Add contractor FK on projects (was just a text field before)
ALTER TABLE public.projects ADD COLUMN IF NOT EXISTS contractor_id uuid REFERENCES public.contractors(id);

-- Now that public.contractors exists, attach the FK deferred from I-2 above
DO $$ BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'boq_submissions_contractor_id_fkey'
  ) THEN
    ALTER TABLE public.boq_submissions
      ADD CONSTRAINT boq_submissions_contractor_id_fkey
      FOREIGN KEY (contractor_id) REFERENCES public.contractors(id) ON DELETE SET NULL;
  END IF;
END $$;

-- ============================================================================
-- I-4: SECTORS TABLE (replaces hardcoded DefenseHQ sectors)
-- Readiness is computed live from inspections; sectors define the org scope
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.sectors (
  code             text        PRIMARY KEY,
  name             text        NOT NULL,
  directorate_code text        REFERENCES public.directorates(code),
  commander_id     uuid        REFERENCES auth.users(id),
  alert_level      text        NOT NULL DEFAULT 'Normal'
                               CHECK (alert_level IN ('Normal','Standby','High Risk','Critical')),
  display_order    integer     DEFAULT 0,
  active           boolean     NOT NULL DEFAULT true,
  notes            text,
  created_at       timestamptz DEFAULT now(),
  updated_at       timestamptz DEFAULT now()
);

ALTER TABLE public.sectors ENABLE ROW LEVEL SECURITY;
CREATE POLICY sectors_read  ON public.sectors FOR SELECT USING (auth.uid() IS NOT NULL);
CREATE POLICY sectors_write ON public.sectors FOR ALL   USING (public.is_admin_or_above());

-- Seed default sectors
INSERT INTO public.sectors (code, name, directorate_code, alert_level, display_order) VALUES
  ('SECTOR_ALPHA', 'Sector Alpha — Training Command',        'DESE',  'Normal',    1),
  ('SECTOR_BRAVO', 'Sector Bravo — Central Armoury',         NULL,    'Normal',    2),
  ('SECTOR_CHARLIE','Sector Charlie — Strategic Engineering','DEME',  'Normal',    3),
  ('SECTOR_DELTA', 'Sector Delta — Hazard Containment',      'DEME',  'Normal',    4)
ON CONFLICT (code) DO NOTHING;

-- inspections score columns are added by I-7 below, but this view needs them now
ALTER TABLE public.inspections
  ADD COLUMN IF NOT EXISTS final_score       numeric(5,2),
  ADD COLUMN IF NOT EXISTS risk_band         text CHECK (risk_band IN ('A','B','C','D','F')),
  ADD COLUMN IF NOT EXISTS score_updated_at  timestamptz,
  ADD COLUMN IF NOT EXISTS template_version  integer DEFAULT 1;

-- View: live sector readiness from real inspection scores
CREATE OR REPLACE VIEW public.sector_readiness AS
  SELECT
    s.code,
    s.name,
    s.directorate_code,
    s.alert_level,
    s.display_order,
    s.active,
    COALESCE(ROUND(AVG(i.final_score)::numeric, 1), 0) AS avg_score,
    COUNT(i.id) FILTER (WHERE i.status IN ('in_progress','submitted','under_review')) AS active_inspections,
    COUNT(i.id) FILTER (WHERE i.status = 'approved' AND i.score_updated_at > now() - interval '90 days') AS recent_passed
  FROM public.sectors s
  LEFT JOIN public.inspections i
    ON i.directorate_code = s.directorate_code
    AND i.status NOT IN ('draft','cancelled')
  GROUP BY s.code, s.name, s.directorate_code, s.alert_level, s.display_order, s.active;

-- ============================================================================
-- I-7: INSPECTION SCORE PERSISTENCE  /  I-15: TEMPLATE VERSIONING
-- ============================================================================

ALTER TABLE public.inspections
  ADD COLUMN IF NOT EXISTS final_score       numeric(5,2),
  ADD COLUMN IF NOT EXISTS risk_band         text CHECK (risk_band IN ('A','B','C','D','F')),
  ADD COLUMN IF NOT EXISTS score_updated_at  timestamptz,
  ADD COLUMN IF NOT EXISTS template_version  integer DEFAULT 1;

ALTER TABLE public.modules
  ADD COLUMN IF NOT EXISTS version    integer     NOT NULL DEFAULT 1,
  ADD COLUMN IF NOT EXISTS updated_at timestamptz DEFAULT now();

-- Trigger: bump module version when items change
CREATE OR REPLACE FUNCTION public.bump_module_version()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  UPDATE public.modules SET version = version + 1, updated_at = now()
  WHERE code = (SELECT m.code FROM public.modules m
                JOIN public.inspection_sections s ON true
                JOIN public.inspection_items ii ON ii.section_id = s.id
                WHERE ii.id = NEW.id LIMIT 1);
  RETURN NEW;
END;
$$;

-- ============================================================================
-- I-9: INSPECTION EVIDENCE INTEGRITY HASH  /  I-13: VERSION CONTROL
-- ============================================================================

ALTER TABLE public.evidence
  ADD COLUMN IF NOT EXISTS sha256_hash    text,
  ADD COLUMN IF NOT EXISTS version        integer     DEFAULT 1,
  ADD COLUMN IF NOT EXISTS supersedes_id  uuid        REFERENCES public.evidence(id),
  ADD COLUMN IF NOT EXISTS document_title text,
  ADD COLUMN IF NOT EXISTS uploaded_by    uuid        REFERENCES auth.users(id);

-- ============================================================================
-- I-10: ACTING AUTHORITY DELEGATION
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.acting_authority_delegations (
  id                uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  delegator_id      uuid        NOT NULL REFERENCES auth.users(id),
  delegate_id       uuid        NOT NULL REFERENCES auth.users(id),
  delegator_role    text        NOT NULL,
  effective_from    timestamptz NOT NULL,
  effective_until   timestamptz NOT NULL,
  scope             text        NOT NULL DEFAULT 'directorate'
                                CHECK (scope IN ('all','directorate','formation','unit')),
  scope_code        text,
  reason            text        NOT NULL,
  approved_by       uuid        REFERENCES auth.users(id),
  status            text        NOT NULL DEFAULT 'pending'
                                CHECK (status IN ('pending','active','expired','revoked')),
  revoked_at        timestamptz,
  revoked_reason    text,
  created_at        timestamptz DEFAULT now(),
  CONSTRAINT delegation_different_users CHECK (delegator_id <> delegate_id),
  CONSTRAINT delegation_future CHECK (effective_until > effective_from)
);

CREATE INDEX IF NOT EXISTS idx_delegations_active ON public.acting_authority_delegations(delegate_id, status)
  WHERE status = 'active';

ALTER TABLE public.acting_authority_delegations ENABLE ROW LEVEL SECURITY;

CREATE POLICY delegations_read  ON public.acting_authority_delegations FOR SELECT USING (
  delegator_id = auth.uid() OR delegate_id = auth.uid() OR public.is_admin_or_above()
);
CREATE POLICY delegations_insert ON public.acting_authority_delegations FOR INSERT WITH CHECK (
  delegator_id = auth.uid()
  AND public.my_role_code() IN ('director','commander','admin','platform_owner','super_admin')
);
CREATE POLICY delegations_update ON public.acting_authority_delegations FOR UPDATE USING (
  public.is_admin_or_above() OR delegator_id = auth.uid()
);

-- Helper: check if a user has delegated authority for a role
CREATE OR REPLACE FUNCTION public.has_delegated_authority(p_user_id uuid, p_role text)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.acting_authority_delegations
    WHERE delegate_id = p_user_id
      AND delegator_role = p_role
      AND status = 'active'
      AND effective_from <= now()
      AND effective_until >= now()
  );
$$;

-- ============================================================================
-- I-11: BROADCAST ACKNOWLEDGEMENTS
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.broadcast_acknowledgements (
  id                uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  broadcast_id      text        NOT NULL,   -- broadcast ID from broadcastService
  recipient_id      uuid        NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  required_by       timestamptz,
  acknowledged_at   timestamptz,
  status            text        NOT NULL DEFAULT 'pending'
                                CHECK (status IN ('pending','acknowledged','overdue')),
  created_at        timestamptz DEFAULT now(),
  UNIQUE (broadcast_id, recipient_id)
);

CREATE INDEX IF NOT EXISTS idx_broadcast_acks_pending ON public.broadcast_acknowledgements(recipient_id, status)
  WHERE status = 'pending';

ALTER TABLE public.broadcast_acknowledgements ENABLE ROW LEVEL SECURITY;

CREATE POLICY broadcast_acks_read   ON public.broadcast_acknowledgements FOR SELECT USING (
  recipient_id = auth.uid() OR public.is_admin_or_above()
);
CREATE POLICY broadcast_acks_insert ON public.broadcast_acknowledgements FOR INSERT WITH CHECK (
  -- Only admins/system can create ack requirements; users can self-acknowledge
  public.is_admin_or_above() OR recipient_id = auth.uid()
);
CREATE POLICY broadcast_acks_update ON public.broadcast_acknowledgements FOR UPDATE USING (
  recipient_id = auth.uid()
);

-- ============================================================================
-- INDEXES
-- ============================================================================

CREATE INDEX IF NOT EXISTS idx_directorates_commander ON public.directorates(commander_id);
CREATE INDEX IF NOT EXISTS idx_formations_directorate ON public.formations(directorate_code);
CREATE INDEX IF NOT EXISTS idx_units_formation        ON public.units(formation_id);
CREATE INDEX IF NOT EXISTS idx_units_commander        ON public.units(commander_id);
CREATE INDEX IF NOT EXISTS idx_inspections_unit       ON public.inspections(unit_id);
CREATE INDEX IF NOT EXISTS idx_inspections_score      ON public.inspections(final_score) WHERE final_score IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_boq_submissions_proj   ON public.boq_submissions(project_id);
CREATE INDEX IF NOT EXISTS idx_boq_items_sub          ON public.boq_items(submission_id);
CREATE INDEX IF NOT EXISTS idx_contractors_status     ON public.contractors(status);
CREATE INDEX IF NOT EXISTS idx_contractor_evals_cid   ON public.contractor_evaluations(contractor_id);
CREATE INDEX IF NOT EXISTS idx_evidence_hash          ON public.evidence(sha256_hash) WHERE sha256_hash IS NOT NULL;

-- ============================================================================
-- TRIGGERS: updated_at
-- ============================================================================

DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'trg_directorates_updated_at') THEN
    CREATE TRIGGER trg_directorates_updated_at BEFORE UPDATE ON public.directorates FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
  END IF;
END $$;

DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'trg_formations_updated_at') THEN
    CREATE TRIGGER trg_formations_updated_at BEFORE UPDATE ON public.formations FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
  END IF;
END $$;

DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'trg_units_updated_at') THEN
    CREATE TRIGGER trg_units_updated_at BEFORE UPDATE ON public.units FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
  END IF;
END $$;

DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'trg_contractors_updated_at') THEN
    CREATE TRIGGER trg_contractors_updated_at BEFORE UPDATE ON public.contractors FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
  END IF;
END $$;

DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'trg_sectors_updated_at') THEN
    CREATE TRIGGER trg_sectors_updated_at BEFORE UPDATE ON public.sectors FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
  END IF;
END $$;

DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'trg_modules_updated_at') THEN
    CREATE TRIGGER trg_modules_updated_at BEFORE UPDATE ON public.modules FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
  END IF;
END $$;


-- >>>>>>>>>> 20260531000002_nice_to_have.sql
-- =============================================================================
-- DDSE Nice-to-Have Findings Migration
-- Covers N-2, N-3, N-5, N-6 schema requirements.
-- Run after 20260531000001_important_findings.sql
-- =============================================================================

-- ============================================================================
-- N-3: FULL-TEXT SEARCH — Enable pg_trgm for fuzzy cross-module search
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS pg_trgm;

-- GIN indexes for fast trigram search across critical text columns
CREATE INDEX IF NOT EXISTS idx_inspections_fts    ON public.inspections    USING GIN (title gin_trgm_ops);
CREATE INDEX IF NOT EXISTS idx_findings_fts       ON public.findings       USING GIN (title gin_trgm_ops, detail gin_trgm_ops);
CREATE INDEX IF NOT EXISTS idx_reports_fts        ON public.reports        USING GIN (title gin_trgm_ops, executive_summary gin_trgm_ops);
CREATE INDEX IF NOT EXISTS idx_hazards_fts        ON public.hazard_assessments USING GIN (hazard_title gin_trgm_ops, observations gin_trgm_ops);
CREATE INDEX IF NOT EXISTS idx_projects_fts       ON public.projects       USING GIN (title gin_trgm_ops, location gin_trgm_ops);

-- ============================================================================
-- N-2: INSPECTION SCHEDULING MODULE
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.inspection_schedules (
  id                 uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  title              text        NOT NULL,
  module_code        text        NOT NULL REFERENCES public.modules(code),
  directorate_code   text        NOT NULL,
  unit_id            uuid        REFERENCES public.units(id),
  frequency          text        NOT NULL DEFAULT 'quarterly'
                                 CHECK (frequency IN ('weekly','monthly','quarterly','biannual','annual','one_off')),
  scheduled_date     date        NOT NULL,
  scheduled_time     time,
  lead_inspector_id  uuid        REFERENCES auth.users(id),
  status             text        NOT NULL DEFAULT 'scheduled'
                                 CHECK (status IN ('scheduled','confirmed','in_progress','completed','cancelled','overdue')),
  inspection_id      uuid        REFERENCES public.inspections(id),  -- linked when started
  notes              text,
  recurrence_rule    text,       -- iCal-style RRULE for repeating schedules
  next_occurrence    date,       -- computed next date for recurring schedules
  created_by         uuid        NOT NULL REFERENCES auth.users(id),
  created_at         timestamptz DEFAULT now(),
  updated_at         timestamptz DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.inspection_schedule_reminders (
  id             uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  schedule_id    uuid        NOT NULL REFERENCES public.inspection_schedules(id) ON DELETE CASCADE,
  remind_at      timestamptz NOT NULL,
  sent           boolean     NOT NULL DEFAULT false,
  sent_at        timestamptz,
  created_at     timestamptz DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_schedules_date        ON public.inspection_schedules(scheduled_date);
CREATE INDEX IF NOT EXISTS idx_schedules_directorate ON public.inspection_schedules(directorate_code);
CREATE INDEX IF NOT EXISTS idx_schedules_inspector   ON public.inspection_schedules(lead_inspector_id);
CREATE INDEX IF NOT EXISTS idx_schedules_status      ON public.inspection_schedules(status);

ALTER TABLE public.inspection_schedules ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.inspection_schedule_reminders ENABLE ROW LEVEL SECURITY;

CREATE POLICY sched_read  ON public.inspection_schedules FOR SELECT USING (
  auth.uid() IS NOT NULL AND (
    public.is_admin_or_above()
    OR directorate_code = public.my_directorate()
    OR lead_inspector_id = auth.uid()
  )
);
CREATE POLICY sched_write ON public.inspection_schedules FOR ALL USING (
  public.is_admin_or_above()
  OR (directorate_code = public.my_directorate()
      AND public.my_role_code() IN ('commander','admin','engineering_officer','inspection_officer'))
);
CREATE POLICY sched_rem_read  ON public.inspection_schedule_reminders FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.inspection_schedules s WHERE s.id = schedule_id
    AND (public.is_admin_or_above() OR s.directorate_code = public.my_directorate()))
);

DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'trg_schedules_updated_at') THEN
    CREATE TRIGGER trg_schedules_updated_at BEFORE UPDATE ON public.inspection_schedules
      FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
  END IF;
END $$;

-- ============================================================================
-- N-5: TWO-PERSON INTEGRITY (TPI)
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.tpi_requests (
  id                uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  action_type       text        NOT NULL
                                CHECK (action_type IN ('report_approval','armoury_inspection','emergency_lockdown','role_change','data_export','budget_approval')),
  entity_type       text        NOT NULL,
  entity_id         uuid,
  description       text        NOT NULL,
  classification    text        NOT NULL DEFAULT 'TOP_SECRET',
  initiator_id      uuid        NOT NULL REFERENCES auth.users(id),
  initiator_role    text        NOT NULL,
  confirmer_id      uuid        REFERENCES auth.users(id),
  confirmer_role    text,
  status            text        NOT NULL DEFAULT 'pending'
                                CHECK (status IN ('pending','confirmed','rejected','expired','cancelled')),
  expires_at        timestamptz NOT NULL DEFAULT (now() + interval '1 hour'),
  confirmed_at      timestamptz,
  rejected_at       timestamptz,
  rejection_reason  text,
  audit_hash        text,       -- SHA-256 of (action_type||entity_id||initiator_id||confirmer_id||timestamp)
  created_at        timestamptz DEFAULT now(),
  CONSTRAINT tpi_different_persons CHECK (initiator_id <> confirmer_id)
);

CREATE INDEX IF NOT EXISTS idx_tpi_status      ON public.tpi_requests(status) WHERE status = 'pending';
CREATE INDEX IF NOT EXISTS idx_tpi_initiator   ON public.tpi_requests(initiator_id);
CREATE INDEX IF NOT EXISTS idx_tpi_entity      ON public.tpi_requests(entity_type, entity_id);

ALTER TABLE public.tpi_requests ENABLE ROW LEVEL SECURITY;

CREATE POLICY tpi_read ON public.tpi_requests FOR SELECT USING (
  initiator_id = auth.uid() OR confirmer_id = auth.uid() OR public.is_admin_or_above()
);
CREATE POLICY tpi_insert ON public.tpi_requests FOR INSERT WITH CHECK (
  auth.uid() = initiator_id
  AND public.my_role_code() IN ('platform_owner','super_admin','director','commander','admin')
);
CREATE POLICY tpi_update ON public.tpi_requests FOR UPDATE USING (
  -- Only the confirmer (a different person) can accept
  (confirmer_id = auth.uid() AND initiator_id <> auth.uid())
  OR public.is_admin_or_above()
);

-- ============================================================================
-- N-6: INCIDENT TIMELINE / AFTER-ACTION REPORT (AAR)
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.incidents (
  id                   uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  incident_number      text        NOT NULL UNIQUE,  -- e.g. INC-2025-001
  title                text        NOT NULL,
  incident_type        text        NOT NULL
                                   CHECK (incident_type IN ('safety','security','operational','environmental','equipment','personnel','other')),
  severity             text        NOT NULL DEFAULT 'MEDIUM'
                                   CHECK (severity IN ('CRITICAL','HIGH','MEDIUM','LOW')),
  status               text        NOT NULL DEFAULT 'open'
                                   CHECK (status IN ('open','investigating','under_review','closed','archived')),
  occurred_at          timestamptz NOT NULL,
  reported_at          timestamptz NOT NULL DEFAULT now(),
  location             text,
  directorate_code     text        NOT NULL,
  unit_id              uuid        REFERENCES public.units(id),
  project_id           uuid        REFERENCES public.projects(id),
  hazard_assessment_id uuid        REFERENCES public.hazard_assessments(id),
  initial_description  text        NOT NULL,
  immediate_actions    text,
  reported_by          uuid        NOT NULL REFERENCES auth.users(id),
  investigating_officer uuid       REFERENCES auth.users(id),
  classification       text        DEFAULT 'RESTRICTED',
  closed_at            timestamptz,
  created_at           timestamptz DEFAULT now(),
  updated_at           timestamptz DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.incident_timeline (
  id            uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  incident_id   uuid        NOT NULL REFERENCES public.incidents(id) ON DELETE CASCADE,
  occurred_at   timestamptz NOT NULL,
  title         text        NOT NULL,
  description   text        NOT NULL,
  actor         text,
  evidence_ref  text,
  display_order integer     DEFAULT 0,
  created_by    uuid        NOT NULL REFERENCES auth.users(id),
  created_at    timestamptz DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.after_action_reports (
  id                   uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  incident_id          uuid        NOT NULL REFERENCES public.incidents(id) ON DELETE CASCADE UNIQUE,
  executive_summary    text,
  root_cause           text,
  contributing_factors text[],
  immediate_actions_taken text,
  corrective_actions   text[],
  lessons_learned      text[],
  recommendations      text[],
  prepared_by          uuid        NOT NULL REFERENCES auth.users(id),
  reviewed_by          uuid        REFERENCES auth.users(id),
  approved_by          uuid        REFERENCES auth.users(id),
  status               text        NOT NULL DEFAULT 'draft'
                                   CHECK (status IN ('draft','under_review','approved','published')),
  approved_at          timestamptz,
  created_at           timestamptz DEFAULT now(),
  updated_at           timestamptz DEFAULT now()
);

-- Auto-generate incident number
CREATE OR REPLACE FUNCTION public.generate_incident_number()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE
  yr  text := to_char(now(), 'YYYY');
  seq integer;
BEGIN
  SELECT COUNT(*) + 1 INTO seq
  FROM public.incidents
  WHERE incident_number LIKE 'INC-' || yr || '-%';
  NEW.incident_number := 'INC-' || yr || '-' || LPAD(seq::text, 3, '0');
  RETURN NEW;
END;
$$;

DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'trg_incident_number') THEN
    CREATE TRIGGER trg_incident_number BEFORE INSERT ON public.incidents
      FOR EACH ROW WHEN (NEW.incident_number IS NULL OR NEW.incident_number = '')
      EXECUTE FUNCTION public.generate_incident_number();
  END IF;
END $$;

CREATE INDEX IF NOT EXISTS idx_incidents_directorate ON public.incidents(directorate_code);
CREATE INDEX IF NOT EXISTS idx_incidents_status      ON public.incidents(status);
CREATE INDEX IF NOT EXISTS idx_incidents_occurred    ON public.incidents(occurred_at DESC);
CREATE INDEX IF NOT EXISTS idx_incident_timeline     ON public.incident_timeline(incident_id, display_order);

ALTER TABLE public.incidents          ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.incident_timeline  ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.after_action_reports ENABLE ROW LEVEL SECURITY;

CREATE POLICY incidents_read ON public.incidents FOR SELECT USING (
  public.is_admin_or_above()
  OR directorate_code = public.my_directorate()
  OR reported_by = auth.uid()
);
CREATE POLICY incidents_insert ON public.incidents FOR INSERT WITH CHECK (
  auth.uid() = reported_by
);
CREATE POLICY incidents_update ON public.incidents FOR UPDATE USING (
  public.is_admin_or_above()
  OR (directorate_code = public.my_directorate()
      AND public.my_role_code() IN ('safety_officer','commander','admin'))
);

CREATE POLICY timeline_read  ON public.incident_timeline FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.incidents i WHERE i.id = incident_id
    AND (i.directorate_code = public.my_directorate() OR public.is_admin_or_above() OR i.reported_by = auth.uid()))
);
CREATE POLICY timeline_write ON public.incident_timeline FOR ALL USING (
  EXISTS (SELECT 1 FROM public.incidents i WHERE i.id = incident_id
    AND (i.directorate_code = public.my_directorate() OR public.is_admin_or_above()))
);

CREATE POLICY aar_read ON public.after_action_reports FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.incidents i WHERE i.id = incident_id
    AND (i.directorate_code = public.my_directorate() OR public.is_admin_or_above()))
);
CREATE POLICY aar_write ON public.after_action_reports FOR ALL USING (
  prepared_by = auth.uid() OR public.is_admin_or_above()
);

DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'trg_incidents_updated_at') THEN
    CREATE TRIGGER trg_incidents_updated_at BEFORE UPDATE ON public.incidents
      FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'trg_aar_updated_at') THEN
    CREATE TRIGGER trg_aar_updated_at BEFORE UPDATE ON public.after_action_reports
      FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
  END IF;
END $$;


-- >>>>>>>>>> 20260810120000_module_templates.sql
-- =============================================================================
-- DDSE Migration: Module evaluation question templates
--
-- Adds a JSONB "template" blueprint to public.modules (sections + checklist
-- items transcribed from the DDSE evaluation handbook), and registers the
-- four modules from that handbook that had no corresponding module row yet.
-- create-inspection clones a module's template into inspection_sections /
-- inspection_items at inspection-creation time (see supabase/functions/
-- create-inspection), so every new evaluation starts pre-populated with the
-- real question set for its department instead of empty.
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 1. Template column
-- ---------------------------------------------------------------------------
ALTER TABLE public.modules
  ADD COLUMN IF NOT EXISTS template jsonb NOT NULL DEFAULT '{"sections":[]}'::jsonb;

COMMENT ON COLUMN public.modules.template IS
  'Blueprint of {sections:[{title,items:[{code,prompt,responseType,weight}]}]} cloned into inspection_sections/inspection_items when a new inspection is created for this module.';

-- ---------------------------------------------------------------------------
-- 2. Register the new evaluation modules from the DDSE handbook
-- ---------------------------------------------------------------------------
INSERT INTO public.modules (code, title, description, classification) VALUES
  ('training_establishments', 'DHQ Training Establishments', 'Evaluation of training establishments — courses, staffing, facilities and outcomes', 'general'),
  ('afsb_nda', 'AFSB (NDA) Selection Board', 'Armed Forces Selection Board evaluation for the Nigerian Defence Academy', 'restricted_security'),
  ('civil_projects', 'Civil Projects Monitoring', 'Monitoring and evaluation of civil works, direct-labour projects and construction quality', 'general'),
  ('hazard_safety', 'Hazard / Safety Assessment', 'Workplace hazard and safety compliance checklist across facilities and operations', 'general')
ON CONFLICT (code) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 3. Seed the template blueprint for every module (existing + new)
-- ---------------------------------------------------------------------------
UPDATE public.modules SET template = '{"sections":[{"title":"Training Establishment Profile","items":[{"code":"1","prompt":"How many departments does the establishment have?","responseType":"narrative","weight":10},{"code":"2","prompt":"How many courses does the department run?","responseType":"narrative","weight":10},{"code":"3","prompt":"How many years does each course last?","responseType":"narrative","weight":10},{"code":"4","prompt":"Are the courses approved by the National Board for Technical Education (NBTE), National University Commission (NUC), or another relevant professional/supervisory body?","responseType":"yes_no","weight":10},{"code":"5","prompt":"How many cadets/students/participants are enlisted for each course?","responseType":"narrative","weight":10},{"code":"6","prompt":"Are there members of other security services (sister services) personnel among the students?","responseType":"yes_no","weight":10},{"code":"7","prompt":"What percentage of students are from other security services?","responseType":"narrative","weight":10},{"code":"8","prompt":"What is the admission procedure?","responseType":"narrative","weight":10},{"code":"9","prompt":"Has DDSE been provided with the various course syllabi?","responseType":"yes_no","weight":10},{"code":"10","prompt":"How many classroom blocks are available for the courses run?","responseType":"narrative","weight":10},{"code":"11","prompt":"How many instructors/lecturers are there per course?","responseType":"narrative","weight":10},{"code":"12","prompt":"What is the academic qualification of the instructors?","responseType":"narrative","weight":10},{"code":"13","prompt":"Are the instructors/lecturers sufficient for the courses run?","responseType":"yes_no","weight":10},{"code":"14","prompt":"Are instructors/lecturers paid their allowances promptly?","responseType":"yes_no","weight":10},{"code":"15","prompt":"Is the present instructors/lecturers allowance adequate?","responseType":"yes_no","weight":10},{"code":"16","prompt":"Are the instructors/lecturers properly accommodated?","responseType":"yes_no","weight":10},{"code":"17","prompt":"Do the teaching aids meet the professional body and NBTE specifications?","responseType":"yes_no","weight":10},{"code":"18","prompt":"Is there a computer centre?","responseType":"yes_no","weight":10},{"code":"19","prompt":"How many computers are available and what is their serviceability?","responseType":"narrative","weight":10},{"code":"20","prompt":"Are cadets/students/participants properly accommodated and fed?","responseType":"yes_no","weight":10},{"code":"21","prompt":"Are the laboratories well equipped and is the equipment maintained?","responseType":"yes_no","weight":10},{"code":"22","prompt":"How often are industrial visits organised for cadets/students/participants?","responseType":"narrative","weight":10},{"code":"23","prompt":"Do cadets/students/participants go for industrial attachments?","responseType":"yes_no","weight":10},{"code":"24","prompt":"Are the hospitals/organisations used for attachments approved by the relevant professional bodies?","responseType":"yes_no","weight":10},{"code":"25","prompt":"Does the establishment attend to patients in its various branches, and is a fee charged for this?","responseType":"yes_no","weight":10},{"code":"26","prompt":"What is done with money realised from any charged fee?","responseType":"narrative","weight":10},{"code":"27","prompt":"What were the cadets/students/participants results for the past five years?","responseType":"narrative","weight":10},{"code":"28","prompt":"Do cadets/students/participants write external exams before graduation?","responseType":"yes_no","weight":10},{"code":"29","prompt":"Are the department’s certificates recognised and registerable with the relevant professional body?","responseType":"yes_no","weight":10},{"code":"30","prompt":"How are practical materials sourced and how is training equipment maintained?","responseType":"narrative","weight":10},{"code":"31","prompt":"How much fund is available for local administration, and is it adequate?","responseType":"narrative","weight":10}]}]}'::jsonb WHERE code = 'training_establishments';
UPDATE public.modules SET template = '{"sections":[{"title":"Administration & Personnel","items":[{"code":"1","prompt":"Manpower — what is the establishment (Estb) strength?","responseType":"narrative","weight":10},{"code":"2","prompt":"Manpower — what is the current holding?","responseType":"narrative","weight":10},{"code":"3","prompt":"Manpower — is there a deficiency or surplus, and by how much?","responseType":"narrative","weight":10},{"code":"4","prompt":"Discipline — what are the prevalent offences?","responseType":"narrative","weight":10},{"code":"5","prompt":"Discipline — has the Minor Offences book been checked?","responseType":"yes_no","weight":10},{"code":"6","prompt":"Discipline — how many disciplinary cases have been recorded since Jan 17?","responseType":"narrative","weight":10},{"code":"7","prompt":"Sick Report — what is the monthly total?","responseType":"narrative","weight":10},{"code":"8","prompt":"Sick Report — what is the prevalent ailment?","responseType":"narrative","weight":10},{"code":"9","prompt":"Leave and Passes — are these being administered properly?","responseType":"yes_no","weight":10},{"code":"10","prompt":"Rotation plan — how effective is it?","responseType":"narrative","weight":10},{"code":"11","prompt":"Sanitation — is the standard of sanitation satisfactory?","responseType":"yes_no","weight":10},{"code":"12","prompt":"How frequent are Durbars, meetings and conferences?","responseType":"narrative","weight":10},{"code":"13","prompt":"Feeding — how adequate is it (RCA and disbursement)?","responseType":"narrative","weight":10},{"code":"14","prompt":"Casevac / recovery of equipment casualty — are arrangements adequate?","responseType":"yes_no","weight":10},{"code":"15","prompt":"KIA/MIA — are records up to date and accounted for?","responseType":"yes_no","weight":10},{"code":"16","prompt":"Pay and Allowances — how regular is the payment of Ops Allowances/RCA?","responseType":"narrative","weight":10},{"code":"17","prompt":"Procurement of drugs — what amount has been released and how is dispensing managed?","responseType":"narrative","weight":10}]},{"title":"Intelligence & Security","items":[{"code":"1","prompt":"Security General — Personnel: is personnel security satisfactory?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Security General — Camp/Barrack: is access control, the perimeter fence and trench/defence layout satisfactory?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Security General — Equipment: is equipment security satisfactory?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Security General — Armoury: is armoury security satisfactory?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Security General — Magazine: is magazine security satisfactory?","responseType":"yes_no","weight":10},{"code":"6","prompt":"Security General — Information gathering / intelligence sources: are these adequate and functioning?","responseType":"yes_no","weight":10}]},{"title":"Operational Matters","items":[{"code":"1","prompt":"Deployment — Personnel: is deployment of personnel appropriate?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Deployment — Equipment: is equipment deployment appropriate?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Deployment — CONOPS: is the concept of operations clear and current?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Deployment — Tasks: are tasks clearly assigned?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Deployment — Plan/Contingency Plan: is there an up-to-date contingency plan?","responseType":"yes_no","weight":10},{"code":"6","prompt":"Deployment — Routine Activities: are patrols/ambushes conducted as required?","responseType":"yes_no","weight":10},{"code":"7","prompt":"Deployment — C-IED Measures: are counter-IED measures in place?","responseType":"yes_no","weight":10},{"code":"8","prompt":"Deployment — Reinforcement capability: is reinforcement capability adequate?","responseType":"yes_no","weight":10},{"code":"9","prompt":"Deployment — Search/Rescue arrangement: is there an adequate search and rescue arrangement?","responseType":"yes_no","weight":10},{"code":"10","prompt":"Deployment — Replenishment of units: is replenishment of units satisfactory?","responseType":"yes_no","weight":10}]},{"title":"Logistics","items":[{"code":"1","prompt":"Accommodation — what type, state and adequacy of accommodation is provided?","responseType":"narrative","weight":10},{"code":"2","prompt":"Kitting — uniforms: are these adequate and serviceable?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Kitting — boots: are these adequate and serviceable?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Kitting — frag jacket: is this adequate and serviceable?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Kitting — ballistic helmet: is this adequate and serviceable?","responseType":"yes_no","weight":10},{"code":"6","prompt":"Repair/maintenance of A & B vehicles and other equipment — is this satisfactory?","responseType":"yes_no","weight":10},{"code":"7","prompt":"Availability of spares — are spares readily available?","responseType":"yes_no","weight":10},{"code":"8","prompt":"POL (Petroleum, Oil and Lubricants) — is supply adequate?","responseType":"yes_no","weight":10},{"code":"9","prompt":"Arms and Ammo Holding — what type, establishment, holding, serviceable and unserviceable quantities are recorded?","responseType":"narrative","weight":10},{"code":"10","prompt":"Equipment — what type, establishment, holding and serviceability status is recorded?","responseType":"narrative","weight":10},{"code":"11","prompt":"Water supply — is it adequate and regular?","responseType":"yes_no","weight":10}]},{"title":"Communication","items":[{"code":"1","prompt":"Communication equipment — what type is held?","responseType":"narrative","weight":10},{"code":"2","prompt":"Communication equipment — what is the establishment holding?","responseType":"narrative","weight":10},{"code":"3","prompt":"Communication equipment — what is the serviceability status?","responseType":"narrative","weight":10}]},{"title":"Training","items":[{"code":"1","prompt":"Is pre-deployment training conducted?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Is in-theatre training conducted?","responseType":"yes_no","weight":10},{"code":"3","prompt":"What is the assessed level of training?","responseType":"narrative","weight":10},{"code":"4","prompt":"Is special training on organic support weapons conducted?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Is training on communication equipment conducted?","responseType":"yes_no","weight":10}]},{"title":"Public Relations","items":[{"code":"1","prompt":"What is the relationship with host communities?","responseType":"narrative","weight":10},{"code":"2","prompt":"Are there any Quick Impact Projects, and if so what?","responseType":"narrative","weight":10}]}]}'::jsonb WHERE code = 'jtf_readiness';
UPDATE public.modules SET template = '{"sections":[{"title":"Security of Personnel","items":[{"code":"1","prompt":"Manning of gates","responseType":"score_5","weight":10},{"code":"2","prompt":"Manning of key locations (Magazine/Armoury)","responseType":"score_5","weight":10},{"code":"3","prompt":"Foot patrol","responseType":"score_5","weight":10},{"code":"4","prompt":"Town pass register","responseType":"score_5","weight":10},{"code":"5","prompt":"Influx of civilians","responseType":"score_5","weight":10},{"code":"6","prompt":"Vetting of dependants/ID cards","responseType":"score_5","weight":10},{"code":"7","prompt":"Tattoo (evening roll call)","responseType":"score_5","weight":10},{"code":"8","prompt":"Bugle calls","responseType":"score_5","weight":10}]},{"title":"Security of Barracks","items":[{"code":"1","prompt":"Perimeter fence","responseType":"score_5","weight":10},{"code":"2","prompt":"Watch towers","responseType":"score_5","weight":10},{"code":"3","prompt":"Entrance/exit gates","responseType":"score_5","weight":10},{"code":"4","prompt":"Visitors book/tag","responseType":"score_5","weight":10},{"code":"5","prompt":"Communication","responseType":"score_5","weight":10},{"code":"6","prompt":"Lighting system","responseType":"score_5","weight":10},{"code":"7","prompt":"Living accommodation","responseType":"score_5","weight":10},{"code":"8","prompt":"Offices","responseType":"score_5","weight":10},{"code":"9","prompt":"Guarding of key points/VIP points","responseType":"score_5","weight":10},{"code":"10","prompt":"Fire fighting equipment","responseType":"score_5","weight":10}]},{"title":"Security of Equipment","items":[{"code":"1","prompt":"Ledger","responseType":"score_5","weight":10},{"code":"2","prompt":"Storage","responseType":"score_5","weight":10},{"code":"3","prompt":"Maintenance","responseType":"score_5","weight":10},{"code":"4","prompt":"Documentation","responseType":"score_5","weight":10},{"code":"5","prompt":"Fire fighting equipment","responseType":"score_5","weight":10}]},{"title":"Security of Armoury","items":[{"code":"1","prompt":"Standard of the armoury","responseType":"score_5","weight":10},{"code":"2","prompt":"Racked arms","responseType":"score_5","weight":10},{"code":"3","prompt":"Unracked arms","responseType":"score_5","weight":10},{"code":"4","prompt":"Chained weapons","responseType":"score_5","weight":10},{"code":"5","prompt":"Unchained weapons","responseType":"score_5","weight":10},{"code":"6","prompt":"Lock condition","responseType":"score_5","weight":10},{"code":"7","prompt":"Movement/inspection register","responseType":"score_5","weight":10},{"code":"8","prompt":"Location suitability","responseType":"score_5","weight":10},{"code":"9","prompt":"Guards/guard house","responseType":"score_5","weight":10},{"code":"10","prompt":"Guard standing orders","responseType":"score_5","weight":10},{"code":"11","prompt":"Fire fighting equipment","responseType":"score_5","weight":10},{"code":"12","prompt":"Lightning protection","responseType":"score_5","weight":10},{"code":"13","prompt":"Access to the keys","responseType":"score_5","weight":10}]},{"title":"Security of Magazine","items":[{"code":"1","prompt":"State of the magazine","responseType":"score_5","weight":10},{"code":"2","prompt":"Location suitability","responseType":"score_5","weight":10},{"code":"3","prompt":"Ammo storage","responseType":"score_5","weight":10},{"code":"4","prompt":"Ammo diary (AB 99)","responseType":"score_5","weight":10},{"code":"5","prompt":"Ammo state record (AFB 2763)","responseType":"score_5","weight":10},{"code":"6","prompt":"Issuing/visiting registers","responseType":"score_5","weight":10},{"code":"7","prompt":"Fire fighting equipment","responseType":"score_5","weight":10},{"code":"8","prompt":"Guards/accommodation","responseType":"score_5","weight":10},{"code":"9","prompt":"Guard standing orders","responseType":"score_5","weight":10},{"code":"10","prompt":"Perimeter fence","responseType":"score_5","weight":10},{"code":"11","prompt":"Lighting","responseType":"score_5","weight":10},{"code":"12","prompt":"Access to the keys","responseType":"score_5","weight":10},{"code":"13","prompt":"Maintenance of ammo","responseType":"score_5","weight":10},{"code":"14","prompt":"Ventilation","responseType":"score_5","weight":10},{"code":"15","prompt":"Communications/radios","responseType":"score_5","weight":10}]}]}'::jsonb WHERE code = 'general_security';
UPDATE public.modules SET template = '{"sections":[{"title":"Standing Orders & Inspection Books","items":[{"code":"1","prompt":"Is there a standing orders document for the armoury?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Are personnel on guard/sentry duty conversant with the standing orders?","responseType":"yes_no","weight":10},{"code":"3","prompt":"How often do guards relate to / refer back to the standing orders? (Very Often / Not Often / Not at All)","responseType":"narrative","weight":10},{"code":"4","prompt":"Is there an Armoury Inspection Book, and is it maintained regularly (Regular/Irregular)?","responseType":"yes_no","weight":10},{"code":"5","prompt":"How often do the appropriate authorities initial the Armoury Inspection Book to confirm their visits?","responseType":"narrative","weight":10},{"code":"6","prompt":"Is there a Daily Issue Book confirming movement of weapons in and out?","responseType":"yes_no","weight":10},{"code":"7","prompt":"Are there other books maintained besides the standing orders, inspection and daily issue books? If yes, name them.","responseType":"narrative","weight":10}]},{"title":"Guards & Sentries","items":[{"code":"1","prompt":"Are there guards/sentries posted at the armoury?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Are the guards/sentries adequate in number (Adequate/Inadequate)?","responseType":"yes_no","weight":10},{"code":"3","prompt":"What is their strength (Less than one Section / One Section / More than a Section)?","responseType":"narrative","weight":10},{"code":"4","prompt":"How are they deployed (Centralized / Dispersed)?","responseType":"narrative","weight":10},{"code":"5","prompt":"For how many hours are they on duty (6 Hrs / 12 Hrs / 24 Hrs)?","responseType":"narrative","weight":10},{"code":"6","prompt":"How are the guards maintained/fed (Centrally Fed / Self Sustained or on RCA)?","responseType":"narrative","weight":10},{"code":"7","prompt":"What is the rotation plan — for how long are companies deployed to the armoury?","responseType":"narrative","weight":10}]},{"title":"Lighting, Weapons & Ammunition","items":[{"code":"1","prompt":"Is the lighting system in the armoury adequate?","responseType":"yes_no","weight":10},{"code":"2","prompt":"What types of weapons are held in the armoury inventory (e.g. G3, FN, AK47, Pistols General, GPMG, MMG)?","responseType":"narrative","weight":10},{"code":"3","prompt":"What is the state (serviceable/unserviceable quantities) of each weapon type held?","responseType":"narrative","weight":10},{"code":"4","prompt":"How are the weapons stored (Racked & Chained / Racked / Chained / Other)?","responseType":"narrative","weight":10},{"code":"5","prompt":"How often are the weapons cleaned (Frequently / Less Frequently / As Required / Not At All)?","responseType":"narrative","weight":10},{"code":"6","prompt":"Are there weapons in the armoury not organic to the Unit/Formation? List types and quantities.","responseType":"narrative","weight":10},{"code":"7","prompt":"Is there any ammunition of any sort kept in the armoury, and if so why?","responseType":"yes_no","weight":10},{"code":"8","prompt":"Ammunition is supposed to be kept in the magazine, not the armoury — is this being complied with?","responseType":"yes_no","weight":10}]},{"title":"Fire Safety","items":[{"code":"1","prompt":"Is the fire-fighting arrangement in the armoury adequate?","responseType":"yes_no","weight":10},{"code":"2","prompt":"What types of fire extinguishers are available (Liquidized / Powdered / Others)?","responseType":"narrative","weight":10},{"code":"3","prompt":"Are there designated fire points?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Are the fire extinguishers/fire points serviceable?","responseType":"yes_no","weight":10}]}]}'::jsonb WHERE code = 'armoury';
UPDATE public.modules SET template = '{"sections":[{"title":"Magazine Security Evaluation","items":[{"code":"1","prompt":"Is the magazine well sited?","responseType":"yes_no","weight":10},{"code":"2","prompt":"What types of ammunition are stored in the magazine?","responseType":"narrative","weight":10},{"code":"3","prompt":"Does the magazine have double doors?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Is the magazine fenced?","responseType":"yes_no","weight":10},{"code":"5","prompt":"What type of fencing material is used (Wall / Wire / Zinc)?","responseType":"narrative","weight":10},{"code":"6","prompt":"How is the security rated (Fair / Adequate / Not Adequate)?","responseType":"narrative","weight":10},{"code":"7","prompt":"Are there guards/sentries on duty?","responseType":"yes_no","weight":10},{"code":"8","prompt":"How many guards are posted (2 Men / 4 Men / A Section)?","responseType":"narrative","weight":10},{"code":"9","prompt":"Is there a guard house?","responseType":"yes_no","weight":10},{"code":"10","prompt":"Are the guard house and grounds well kept?","responseType":"yes_no","weight":10},{"code":"11","prompt":"Are there record books maintained?","responseType":"yes_no","weight":10},{"code":"12","prompt":"Are the records well kept?","responseType":"yes_no","weight":10},{"code":"13","prompt":"What is the frequency of visitors to the magazine (Regular / Not Regular)?","responseType":"narrative","weight":10},{"code":"14","prompt":"Are there SOPs spelling out the rules and regulations for the magazine?","responseType":"yes_no","weight":10},{"code":"15","prompt":"Is the lighting system adequate?","responseType":"yes_no","weight":10},{"code":"16","prompt":"Is the ventilation adequate?","responseType":"yes_no","weight":10},{"code":"17","prompt":"Is the ammunition kept in cases?","responseType":"yes_no","weight":10},{"code":"18","prompt":"Who holds the keys to the magazine (CO / Adjt / CO & Adjt / Others)?","responseType":"narrative","weight":10},{"code":"19","prompt":"What is the condition of the building (Leaking / Needs Repairs / Suitable)?","responseType":"narrative","weight":10},{"code":"20","prompt":"Are there provisions for fire fighting?","responseType":"yes_no","weight":10},{"code":"21","prompt":"Is a communication facility available at the magazine?","responseType":"yes_no","weight":10}]}]}'::jsonb WHERE code = 'magazine';
UPDATE public.modules SET template = '{"sections":[{"title":"Individual Soldier","items":[{"code":"1","prompt":"Physical appearance — haircut/neck shave","responseType":"score_5","weight":10},{"code":"2","prompt":"Physical appearance — physique (obesity)","responseType":"score_5","weight":10},{"code":"3","prompt":"Physical appearance — finger nails","responseType":"score_5","weight":10},{"code":"4","prompt":"Turn out","responseType":"score_5","weight":10},{"code":"5","prompt":"Uniforms/boots","responseType":"score_5","weight":10},{"code":"6","prompt":"Personal equipment — name tag","responseType":"score_5","weight":10},{"code":"7","prompt":"Personal equipment — ID card","responseType":"score_5","weight":10},{"code":"8","prompt":"Personal equipment — driving license (drivers only)","responseType":"score_5","weight":10},{"code":"9","prompt":"Personal hygiene","responseType":"score_5","weight":10},{"code":"10","prompt":"General welfare","responseType":"score_5","weight":10}]},{"title":"Personnel Documents","items":[{"code":"1","prompt":"Pay card/form","responseType":"score_5","weight":10},{"code":"2","prompt":"Company record file","responseType":"score_5","weight":10},{"code":"3","prompt":"Battalion records","responseType":"score_5","weight":10},{"code":"4","prompt":"Issue and receipt vouchers","responseType":"score_5","weight":10},{"code":"5","prompt":"Course reports","responseType":"score_5","weight":10},{"code":"6","prompt":"Record of medical fitness","responseType":"score_5","weight":10},{"code":"7","prompt":"Disciplinary records","responseType":"score_5","weight":10},{"code":"8","prompt":"Record of ceremonies","responseType":"score_5","weight":10},{"code":"9","prompt":"Promotion records","responseType":"score_5","weight":10}]},{"title":"Office & Equipment","items":[{"code":"1","prompt":"Layout of the orderly room","responseType":"score_5","weight":10},{"code":"2","prompt":"SOP availability and adherence","responseType":"score_5","weight":10},{"code":"3","prompt":"CO’s/Commander’s office — portraits","responseType":"score_5","weight":10},{"code":"4","prompt":"CO’s/Commander’s office — flags","responseType":"score_5","weight":10},{"code":"5","prompt":"CO’s/Commander’s office — notice board","responseType":"score_5","weight":10},{"code":"6","prompt":"CO’s/Commander’s office — visitors book","responseType":"score_5","weight":10},{"code":"7","prompt":"CO’s/Commander’s office — chronicle of command","responseType":"score_5","weight":10},{"code":"8","prompt":"Computerized scale A parade","responseType":"score_5","weight":10},{"code":"9","prompt":"Schedule of returns","responseType":"score_5","weight":10},{"code":"10","prompt":"Computers/typewriters/photocopiers","responseType":"score_5","weight":10},{"code":"11","prompt":"Furniture (tables, chairs etc)","responseType":"score_5","weight":10},{"code":"12","prompt":"General security of the office/guards","responseType":"score_5","weight":10},{"code":"13","prompt":"Notice board/posters","responseType":"score_5","weight":10},{"code":"14","prompt":"Lighting","responseType":"score_5","weight":10},{"code":"15","prompt":"Condition of toilet and urinary facilities","responseType":"score_5","weight":10},{"code":"16","prompt":"General ventilation of the office","responseType":"score_5","weight":10},{"code":"17","prompt":"Key press","responseType":"score_5","weight":10},{"code":"18","prompt":"Mini safe cabinet","responseType":"score_5","weight":10},{"code":"19","prompt":"Security of documents","responseType":"score_5","weight":10},{"code":"20","prompt":"Vetting of clerks/civilian workers","responseType":"score_5","weight":10},{"code":"21","prompt":"Method of dispatch","responseType":"score_5","weight":10},{"code":"22","prompt":"Dispatch books (in/out)","responseType":"score_5","weight":10},{"code":"23","prompt":"General outlook of the HQs","responseType":"score_5","weight":10}]},{"title":"Quarter Guard","items":[{"code":"1","prompt":"Layout and neatness of the flag, guardroom and detention cells","responseType":"score_5","weight":10},{"code":"2","prompt":"Waste collection and disposal","responseType":"score_5","weight":10},{"code":"3","prompt":"Arrangement of fire fighting equipment","responseType":"score_5","weight":10}]},{"title":"MT Yard","items":[{"code":"1","prompt":"Types of vehicles held (A, B Veh)","responseType":"narrative","weight":10},{"code":"2","prompt":"Number of vehicles","responseType":"narrative","weight":10},{"code":"3","prompt":"Serviceability","responseType":"score_5","weight":10},{"code":"4","prompt":"Major faults","responseType":"narrative","weight":10},{"code":"5","prompt":"Security","responseType":"score_5","weight":10},{"code":"6","prompt":"Vehicle returns","responseType":"score_5","weight":10},{"code":"7","prompt":"Technical manpower","responseType":"score_5","weight":10},{"code":"8","prompt":"Lighting","responseType":"score_5","weight":10},{"code":"9","prompt":"Vehicle documents","responseType":"score_5","weight":10},{"code":"10","prompt":"Fire point","responseType":"score_5","weight":10}]},{"title":"QM Stores","items":[{"code":"1","prompt":"Control stores","responseType":"score_5","weight":10},{"code":"2","prompt":"Clothing stores","responseType":"score_5","weight":10},{"code":"3","prompt":"Nature of the stores","responseType":"narrative","weight":10},{"code":"4","prompt":"Issuing record book/vouchers","responseType":"score_5","weight":10},{"code":"5","prompt":"Fire fighting equipment","responseType":"score_5","weight":10},{"code":"6","prompt":"Security/lighting of the store","responseType":"score_5","weight":10},{"code":"7","prompt":"Relevance of store to the unit","responseType":"score_5","weight":10},{"code":"8","prompt":"Racking system/ID tag","responseType":"score_5","weight":10},{"code":"9","prompt":"Cleaning and maintenance","responseType":"score_5","weight":10}]},{"title":"Medical Fitness","items":[{"code":"1","prompt":"Sick report book","responseType":"score_5","weight":10},{"code":"2","prompt":"Common ailment","responseType":"narrative","weight":10},{"code":"3","prompt":"Annual medical test report","responseType":"score_5","weight":10},{"code":"4","prompt":"Annual PT test report","responseType":"score_5","weight":10},{"code":"5","prompt":"Physique (BMI)","responseType":"score_5","weight":10}]},{"title":"Regimental Activities","items":[{"code":"1","prompt":"Reveille","responseType":"score_5","weight":10},{"code":"2","prompt":"Morning PT/evening games","responseType":"score_5","weight":10},{"code":"3","prompt":"Route march","responseType":"score_5","weight":10},{"code":"4","prompt":"Commander’s parades","responseType":"score_5","weight":10},{"code":"5","prompt":"Barrack inspection","responseType":"score_5","weight":10},{"code":"6","prompt":"Tattoo/bugle calls","responseType":"score_5","weight":10},{"code":"7","prompt":"Records of ceremonies","responseType":"score_5","weight":10},{"code":"8","prompt":"Guard mounting","responseType":"score_5","weight":10},{"code":"9","prompt":"WASA","responseType":"score_5","weight":10},{"code":"10","prompt":"Orderly room procedure","responseType":"score_5","weight":10},{"code":"11","prompt":"Durbar","responseType":"score_5","weight":10},{"code":"12","prompt":"Inter-unit competitions — drill","responseType":"score_5","weight":10}]},{"title":"Discipline","items":[{"code":"1","prompt":"Minor offence book","responseType":"score_5","weight":10},{"code":"2","prompt":"Prevalent offences in the unit","responseType":"narrative","weight":10},{"code":"3","prompt":"Guard room entries","responseType":"score_5","weight":10},{"code":"4","prompt":"AWOL cases","responseType":"narrative","weight":10},{"code":"5","prompt":"Board of Inquiry / Regimental Inquiry records","responseType":"score_5","weight":10}]},{"title":"Drill Square","items":[{"code":"1","prompt":"Location of the parade ground","responseType":"score_5","weight":10},{"code":"2","prompt":"State of the parade ground","responseType":"score_5","weight":10},{"code":"3","prompt":"Marking of the parade ground","responseType":"score_5","weight":10},{"code":"4","prompt":"Saluting dias","responseType":"score_5","weight":10},{"code":"5","prompt":"Maintenance of the parade ground","responseType":"score_5","weight":10},{"code":"6","prompt":"Positioning of flags","responseType":"score_5","weight":10}]},{"title":"Range Classification","items":[{"code":"1","prompt":"Availability of a range area","responseType":"score_5","weight":10},{"code":"2","prompt":"Standard of the range","responseType":"score_5","weight":10},{"code":"3","prompt":"When was the range last classified?","responseType":"narrative","weight":10},{"code":"4","prompt":"Report of range classification available","responseType":"score_5","weight":10}]},{"title":"Mammy Market","items":[{"code":"1","prompt":"General cleanliness including layout","responseType":"score_5","weight":10},{"code":"2","prompt":"Illegal structures present","responseType":"score_5","weight":10},{"code":"3","prompt":"Drainage","responseType":"score_5","weight":10},{"code":"4","prompt":"Abattoir — neatness and disposal of refuse; availability of water drainage","responseType":"score_5","weight":10},{"code":"5","prompt":"Toilet facilities","responseType":"score_5","weight":10},{"code":"6","prompt":"Refuse collection and disposal","responseType":"score_5","weight":10},{"code":"7","prompt":"FFI certificate held by food service personnel and vendors","responseType":"score_5","weight":10},{"code":"8","prompt":"Food storage facilities","responseType":"score_5","weight":10},{"code":"9","prompt":"Signs of termite infestation of buildings","responseType":"score_5","weight":10}]}]}'::jsonb WHERE code = 'personnel';
UPDATE public.modules SET template = '{"sections":[{"title":"Attendance","items":[{"code":"1","prompt":"How many candidates were shortlisted?","responseType":"narrative","weight":10},{"code":"2","prompt":"How many candidates attended?","responseType":"narrative","weight":10},{"code":"3","prompt":"What were the reasons for those absent?","responseType":"narrative","weight":10},{"code":"4","prompt":"How many were screened out before interview?","responseType":"narrative","weight":10},{"code":"5","prompt":"How many faced the final interview?","responseType":"narrative","weight":10},{"code":"6","prompt":"How many made the final list?","responseType":"narrative","weight":10},{"code":"7","prompt":"How many were placed on the reserve list?","responseType":"narrative","weight":10}]},{"title":"Planning & Preparation","items":[{"code":"1","prompt":"Was the general instruction adequate and clear?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Were the questionnaires necessary for the candidates?","responseType":"yes_no","weight":10},{"code":"3","prompt":"What was the duration of the AFSB, and was it applicable/appropriate?","responseType":"narrative","weight":10},{"code":"4","prompt":"What were the criteria for shortlisting candidates?","responseType":"narrative","weight":10},{"code":"5","prompt":"What arrangements are in place for the reception of both panel members and candidates?","responseType":"narrative","weight":10},{"code":"6","prompt":"What were the criteria for screening and verification of candidates?","responseType":"narrative","weight":10},{"code":"7","prompt":"What is the competence level of those responsible for screening and verification of candidates?","responseType":"narrative","weight":10},{"code":"8","prompt":"What is the quality of infrastructure and facilities for medical screening, physical fitness test, aptitude test, psychological evaluation, field activities and oral interview?","responseType":"narrative","weight":10},{"code":"9","prompt":"Have lapses observed from the previous AFSB been addressed?","responseType":"yes_no","weight":10},{"code":"10","prompt":"What measures have been put in place to address the observed lapses?","responseType":"narrative","weight":10}]},{"title":"General Administration","items":[{"code":"1","prompt":"Exams/board location — is it suitable?","responseType":"yes_no","weight":10},{"code":"2","prompt":"What was the composition of the panel/directing staff (DS)?","responseType":"narrative","weight":10},{"code":"3","prompt":"What was the quality of the questions used?","responseType":"narrative","weight":10},{"code":"4","prompt":"Was the security of the questions maintained?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Was the arrangement of the secretariat satisfactory?","responseType":"yes_no","weight":10},{"code":"6","prompt":"How were the scripts marked?","responseType":"narrative","weight":10},{"code":"7","prompt":"What was the relationship between the panel and candidates?","responseType":"narrative","weight":10},{"code":"8","prompt":"How were results announced?","responseType":"narrative","weight":10},{"code":"9","prompt":"Was accommodation satisfactory?","responseType":"yes_no","weight":10},{"code":"10","prompt":"Was feeding satisfactory?","responseType":"yes_no","weight":10},{"code":"11","prompt":"Was finance for the panel/candidates handled adequately?","responseType":"yes_no","weight":10},{"code":"12","prompt":"Was a wash-up (debrief) conducted?","responseType":"yes_no","weight":10},{"code":"13","prompt":"Are there any other administrative arrangements worth noting?","responseType":"narrative","weight":10}]}]}'::jsonb WHERE code = 'afsb_nda';
UPDATE public.modules SET template = '{"sections":[{"title":"SOP Compliance — Project Monitoring Procedure","items":[{"code":"1","prompt":"On award of civil contracts, did the Log Branch forward a copy of the contract to DDSE?","responseType":"yes_no","weight":10},{"code":"2","prompt":"On award of contract for civil works, did DDSE hold a coordinating meeting with the contractor to determine implementation modalities?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Did DLOG/DPROC forward the project documents to DDSE and the benefiting Command/establishment before commencement?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Did the benefiting Command hand over the site to the contractor?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Are project officers supervising and monitoring the project from commencement to completion, with weekly reports rendered to DLOG/DPROC and DDSE through their Acting Authorities?","responseType":"yes_no","weight":10},{"code":"6","prompt":"Are benefiting establishments forwarding weekly reports and pictures of ongoing projects (hard and soft copies) to DHQ (DLOG/DPROC and DDSE)?","responseType":"yes_no","weight":10},{"code":"7","prompt":"Are project officers reporting to their Principal on ongoing projects, copying the Director of Projects and DDSE?","responseType":"yes_no","weight":10},{"code":"8","prompt":"Did DDAB inform DLOG/DPROC and DDSE as soon as the contractor was paid mobilisation fee and other stage payments?","responseType":"yes_no","weight":10},{"code":"9","prompt":"Did DLOG/DPROC carry out a soil test before coming up with the design and BOQ, with the report forwarded to DDSE?","responseType":"yes_no","weight":10},{"code":"10","prompt":"Is the BOQ detailed with each item clearly specified rather than lumped together?","responseType":"yes_no","weight":10},{"code":"11","prompt":"Has the contractor submitted a sealed undertaking by a COREN-certified civil/structural engineer accepting responsibility for structural work?","responseType":"yes_no","weight":10},{"code":"12","prompt":"Have Gantt charts / programme of works been made available by the contractor to Log Branch and DDSE before commencement?","responseType":"yes_no","weight":10},{"code":"13","prompt":"Do the concrete and blocks used meet the specified mix and strength requirements?","responseType":"yes_no","weight":10},{"code":"14","prompt":"Have the contractors presented all architectural and engineering drawings to DDSE during the coordinating meeting for analysis?","responseType":"yes_no","weight":10},{"code":"15","prompt":"For storey buildings, was the frame (slabs, beams, columns) constructed up to roofing level before block work?","responseType":"yes_no","weight":10},{"code":"16","prompt":"Has the contractor shown evidence of varied sources of procurement of materials to ensure quality and standards?","responseType":"yes_no","weight":10},{"code":"17","prompt":"For buildings being handed over, have pressure testing of plumbing works and testing of electrical works been carried out?","responseType":"yes_no","weight":10},{"code":"18","prompt":"Where clusters of projects exist, has a project-monitoring team been constituted for day-to-day inspection under the DDSE Project Officer?","responseType":"yes_no","weight":10},{"code":"19","prompt":"Is the project-monitoring team working directly with DLOG/DPROC and DDSE?","responseType":"yes_no","weight":10},{"code":"20","prompt":"Are approved designs and BOQs being adhered to without unauthorised alteration?","responseType":"yes_no","weight":10},{"code":"21","prompt":"Were final inspections jointly conducted by DLOG/DPROC and DDSE?","responseType":"yes_no","weight":10},{"code":"22","prompt":"Did any job-correction advisory letters or stop-work orders emanate from DLOG/DPROC and DDSE (as required)?","responseType":"yes_no","weight":10}]},{"title":"Project Description & Documentation","items":[{"code":"1","prompt":"Project cost — is the project split into phases, and is the amount part or full project cost?","responseType":"narrative","weight":10},{"code":"2","prompt":"Project goal(s) — what are the specific goals/objectives of the project?","responseType":"narrative","weight":10},{"code":"3","prompt":"Project location — what is the specific location, executing unit and benefiting unit?","responseType":"narrative","weight":10},{"code":"4","prompt":"Project duration — from release of funds to completion/handover, what is the duration?","responseType":"narrative","weight":10},{"code":"5","prompt":"Resources used to implement the project — what are the funding sources, including any additional sources and amounts?","responseType":"narrative","weight":10},{"code":"6","prompt":"Expected short-term and long-term outcomes — how well has the project performed against expected benefits?","responseType":"narrative","weight":10}]},{"title":"Conduct of Evaluation","items":[{"code":"1","prompt":"Project implementation plan — design: what is the design concept, who made it, and was it approved per accepted standards?","responseType":"narrative","weight":10},{"code":"2","prompt":"Project implementation plan — work programme: does the executing unit have a work programme to monitor progress?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Project implementation plan — manpower: is skilled manpower (masons, electricians, plumbers, carpenters, artisans) sufficient in size and quality?","responseType":"narrative","weight":10},{"code":"4","prompt":"Physical inspection and progress of work — have the BOQ, drawings and specifications been collected and studied?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Adherence to specifications — does the work done match the standards specified in the BOQ, drawings and specifications?","responseType":"yes_no","weight":10},{"code":"6","prompt":"Quality of work done — how does the quality measure against set standards?","responseType":"narrative","weight":10},{"code":"7","prompt":"Reconciliation of account records with work done — does the project account balance reconcile with the measured cost of work done?","responseType":"yes_no","weight":10},{"code":"8","prompt":"Likely time of completion — based on the work programme, cash flow and artisan skill, what is the likely completion time?","responseType":"narrative","weight":10},{"code":"9","prompt":"Observations, lapses and comments — what observations, lapses and comments does the evaluator record on preparation and execution?","responseType":"narrative","weight":10},{"code":"10","prompt":"Has the unit the capability to do direct labour, based on its manpower returns showing the various trades?","responseType":"yes_no","weight":10},{"code":"11","prompt":"Were contractors or consultants used, and can this be confirmed from unit records or payments?","responseType":"narrative","weight":10}]},{"title":"Recommendation","items":[{"code":"1","prompt":"Is the formation/unit able to carry out the project?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Is there a need to stop or continue with the project?","responseType":"narrative","weight":10},{"code":"3","prompt":"Is completion of the project possible?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Is a variation of the cost needed?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Has the project been concluded?","responseType":"yes_no","weight":10},{"code":"6","prompt":"Is there any other information that could assist the formation/unit in completing the project?","responseType":"narrative","weight":10}]},{"title":"Construction Work — Foundation","items":[{"code":"1","prompt":"Has the contractor provided a soil test report to determine the right foundation before excavation commences?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Was setting out done correctly with pegs, profile and line in accordance with the design?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Is the foundation trench depth staked out correctly as indicated in the drawing/BOQ?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Does the foundation footing/blinding thickness follow the design?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Are the foundation footings straight and correctly positioned?","responseType":"yes_no","weight":10},{"code":"6","prompt":"For raft foundations, do the reinforcement iron rod sizes match the BOQ specification?","responseType":"yes_no","weight":10},{"code":"7","prompt":"Was the correct laterite filling sand used during foundation filling (not sandy or loamy soil, and free of particles)?","responseType":"yes_no","weight":10},{"code":"8","prompt":"Was the laterite watered/compacted repeatedly after filling until compaction was achieved?","responseType":"yes_no","weight":10},{"code":"9","prompt":"Were hard-core and wire mesh used during foundation works?","responseType":"yes_no","weight":10},{"code":"10","prompt":"Was a damp-proof membrane (DPM) or polythene vapour barrier laid to prevent dampness and water ingress?","responseType":"yes_no","weight":10},{"code":"11","prompt":"Was the right quality of plumbing and electrical piping material used for conduit piping?","responseType":"yes_no","weight":10},{"code":"12","prompt":"Does the cement/sand/granite mixture proportion match the BOQ specification?","responseType":"yes_no","weight":10},{"code":"13","prompt":"Was the right plywood/chipboard panel form work used to secure columns before casting?","responseType":"yes_no","weight":10},{"code":"14","prompt":"Was the cast Damp Proof Course (DPC) watered 12 hours later and consistently thereafter?","responseType":"yes_no","weight":10}]},{"title":"Construction Work — Block Laying","items":[{"code":"1","prompt":"Are all blocks made of stone dust material (concrete block)?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Is the block work plumbed properly and laid straight?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Is there a satisfactory level of quality finish with no evidence of mortar splashes?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Are all plumbing and electrical pipes conduit-installed and correctly positioned?","responseType":"yes_no","weight":10}]},{"title":"Construction Work — Decking","items":[{"code":"1","prompt":"Do the beams and columns follow through and align with the design and BOQ specification?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Do the reinforcement iron rods and sand/cement/granite mixture ratio match the BOQ specification (any reduction amounts to a contract violation)?","responseType":"yes_no","weight":10}]},{"title":"Construction Work — Roofing","items":[{"code":"1","prompt":"Have all roofing timber members undergone preventive treatment and been laid straight, true and fixed correctly?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Is fixing/screwing done evenly and neatly?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Are all tie beams, purlins, rafters and ridge caps placed accurately?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Are all noggins level with each other?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Is the correct gauge supplied for the long-span or other roofing cover per the BOQ specification?","responseType":"yes_no","weight":10},{"code":"6","prompt":"Is the thickness of POP ceiling work at least 2 inches?","responseType":"yes_no","weight":10}]},{"title":"Construction Work — Plastering & External Cladding","items":[{"code":"1","prompt":"Was the right plastering sand used and correctly filtered with a good mix proportion?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Was cladding installed per manufacturer construction manuals with no damaged panels used?","responseType":"yes_no","weight":10}]},{"title":"Construction Work — General Finishes","items":[{"code":"1","prompt":"Are all doors, windows, tiling, electrical and sanitary wares laid properly per the BOQ specification?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Has the contractor provided company evidence for purchase of paint materials before use, per the BOQ recommendation/specification?","responseType":"yes_no","weight":10}]},{"title":"Construction Work — Fencing","items":[{"code":"1","prompt":"Does the excavation depth reach the minimum level beneath ground level?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Is a column base provided for each column?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Are intervals between columns no more than 3.5 metres?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Are expansion joints introduced at wall intervals to allow for ground movement?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Is the fence height at least 3 metres?","responseType":"yes_no","weight":10},{"code":"6","prompt":"Is coping introduced at the top of the fence with iron rods and formwork cast for a flat base and good aesthetics?","responseType":"yes_no","weight":10}]}]}'::jsonb WHERE code = 'civil_projects';
UPDATE public.modules SET template = '{"sections":[{"title":"General Work Environment","items":[{"code":"1","prompt":"Are all worksites clean and orderly?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Are work surfaces kept dry, or are appropriate means taken to assure the surfaces are slip-resistant?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Are all spilled materials or liquids cleaned up immediately?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Is combustible scrap, debris and waste stored safely and removed from the worksite promptly?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Is accumulated combustible dust routinely removed from elevated surfaces, including the overhead structure of buildings?","responseType":"yes_no","weight":10},{"code":"6","prompt":"Is combustible dust cleaned up with a vacuum system to prevent the dust going into suspension?","responseType":"yes_no","weight":10},{"code":"7","prompt":"Is metallic or conductive dust prevented from entering or accumulating on or around electrical enclosures or equipment?","responseType":"yes_no","weight":10},{"code":"8","prompt":"Are covered metal waste cans used for oily and paint-soaked waste?","responseType":"yes_no","weight":10},{"code":"9","prompt":"Are all oil and gas fired devices equipped with flame failure controls that prevent fuel flow if pilots or main burners are not working?","responseType":"yes_no","weight":10},{"code":"10","prompt":"Are paint spray booths, dip tanks and the like cleaned regularly?","responseType":"yes_no","weight":10},{"code":"11","prompt":"Are the minimum number of toilets and washing facilities provided?","responseType":"yes_no","weight":10},{"code":"12","prompt":"Are all toilets and washing facilities clean and sanitary?","responseType":"yes_no","weight":10},{"code":"13","prompt":"Are all work areas adequately illuminated?","responseType":"yes_no","weight":10},{"code":"14","prompt":"Are pits and floor openings covered or otherwise guarded?","responseType":"yes_no","weight":10}]},{"title":"Walkways","items":[{"code":"1","prompt":"Are aisles and passageways kept clear?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Are aisles and walkways marked as appropriate?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Are wet surfaces covered with non-slip materials?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Are holes in the floor, sidewalk or other walking surface repaired properly, covered or otherwise made safe?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Is there safe clearance for walking in aisles where motorised or mechanical handling equipment is operating?","responseType":"yes_no","weight":10},{"code":"6","prompt":"Are spilled materials cleaned up immediately?","responseType":"yes_no","weight":10},{"code":"7","prompt":"Are materials or equipment stored so that sharp projectiles will not interfere with the walkway?","responseType":"yes_no","weight":10},{"code":"8","prompt":"Are changes of direction or elevation readily identifiable?","responseType":"yes_no","weight":10},{"code":"9","prompt":"Are aisles/walkways near moving machinery, welding or similar operations arranged so employees are not subjected to hazards?","responseType":"yes_no","weight":10},{"code":"10","prompt":"Is adequate headroom provided for the entire length of any aisle or walkway?","responseType":"yes_no","weight":10},{"code":"11","prompt":"Are standard guardrails provided wherever aisle or walkway surfaces are elevated more than 30 inches above any adjacent floor or ground?","responseType":"yes_no","weight":10},{"code":"12","prompt":"Are bridges provided over conveyors and similar hazards?","responseType":"yes_no","weight":10}]},{"title":"Floor & Wall Stairways","items":[{"code":"1","prompt":"Are floor openings guarded by a cover, guardrail, or equivalent on all sides (except at stairway/ladder entrances)?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Are toe boards installed around the edges of a permanent floor opening where persons may pass below?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Are skylight screens constructed and mounted to withstand a load of at least 200 pounds?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Is glass in windows, doors and glass walls subject to human impact of sufficient thickness and type for the condition of use?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Are grates or similar covers over floor openings (e.g. floor drains) designed so foot traffic or rolling equipment is unaffected by the grate spacing?","responseType":"yes_no","weight":10},{"code":"6","prompt":"Are unused portions of service pits, and pits not in use, covered or protected by guardrails or equivalent?","responseType":"yes_no","weight":10},{"code":"7","prompt":"Are manhole/trench covers (and supports) in roadways designed to carry a truck rear-axle load of at least 20,000 pounds?","responseType":"yes_no","weight":10},{"code":"8","prompt":"Are floor or wall openings in fire-resistive construction fitted with doors/covers compatible with the fire rating, with self-closing features where appropriate?","responseType":"yes_no","weight":10}]},{"title":"Stairs & Stairways","items":[{"code":"1","prompt":"Are standard stair rails or handrails fitted on all stairways with four or more risers?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Are all stairways at least 22 inches wide?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Do stairs have at least 6′6\" overhead clearance?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Do stairs angle no more than 50 and no less than 30 degrees?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Are hollow-pan type treads and landings filled to nosing level with solid material?","responseType":"yes_no","weight":10},{"code":"6","prompt":"Are step risers uniform from top to bottom, with no riser spacing greater than 7-1/2 inches?","responseType":"yes_no","weight":10},{"code":"7","prompt":"Are steps designed or provided with a slip-resistant surface?","responseType":"yes_no","weight":10},{"code":"8","prompt":"Are stairway handrails located between 30 and 34 inches above the leading edge of stair treads?","responseType":"yes_no","weight":10},{"code":"9","prompt":"Do stairway handrails have at least 1-1/2 inches of clearance from the wall or mounting surface?","responseType":"yes_no","weight":10},{"code":"10","prompt":"Are stairway handrails capable of withstanding a load of 200 pounds, applied in any direction?","responseType":"yes_no","weight":10},{"code":"11","prompt":"Where stairs exit directly into a vehicle-operating area, are adequate barriers and warnings provided?","responseType":"yes_no","weight":10},{"code":"12","prompt":"Do stairway landings have a travel-direction dimension at least equal to the width of the stairway?","responseType":"yes_no","weight":10},{"code":"13","prompt":"Is the vertical distance between stairway landings limited to 12 feet or less?","responseType":"yes_no","weight":10}]},{"title":"Elevated Surfaces","items":[{"code":"1","prompt":"Are signs posted, when appropriate, showing the elevated surface load capacity?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Are surfaces elevated more than 30 inches above the floor or ground provided with standard guardrails?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Are elevated surfaces beneath which people or machinery could be exposed to falling objects provided with standard 4-inch toeboards?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Is a permanent means of access and egress provided to elevated storage and work surfaces?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Is required headroom provided where necessary?","responseType":"yes_no","weight":10},{"code":"6","prompt":"Is material on elevated surfaces piled, stacked or racked to prevent tipping, falling, collapsing, rolling or spreading?","responseType":"yes_no","weight":10},{"code":"7","prompt":"Are dock boards or bridge plates used when transferring materials between docks and trucks or rail cars?","responseType":"yes_no","weight":10}]},{"title":"Exiting / Egress","items":[{"code":"1","prompt":"Are all exits marked with an exit sign and illuminated by a reliable light source?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Are directions to exits, when not immediately apparent, marked with visible signs?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Are doors/passageways/stairways that could be mistaken for exits appropriately marked (\"NOT AN EXIT\", \"TO BASEMENT\", \"STOREROOM\", etc.)?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Do exit signs show the word \"EXIT\" in lettering at least 5 inches high with a stroke at least 1/2 inch wide?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Are exit doors side-hinged?","responseType":"yes_no","weight":10},{"code":"6","prompt":"Are all exits kept free of obstructions?","responseType":"yes_no","weight":10},{"code":"7","prompt":"Are at least two means of egress provided from elevated platforms, pits or rooms where a second exit reduces risk of injury from hazardous substances?","responseType":"yes_no","weight":10},{"code":"8","prompt":"Are there sufficient exits to permit prompt escape in an emergency?","responseType":"yes_no","weight":10},{"code":"9","prompt":"Are special precautions taken to protect employees during construction and repair operations?","responseType":"yes_no","weight":10},{"code":"10","prompt":"Is the number of exits from each floor and from the building itself appropriate for the building occupancy load?","responseType":"yes_no","weight":10},{"code":"11","prompt":"Are exit stairways enclosed by fire-resistive construction appropriate to the building height (2-hour if over 4 storeys, 1-hour elsewhere)?","responseType":"yes_no","weight":10},{"code":"12","prompt":"Where ramps are used as part of required exiting, is the slope limited to 1-foot vertical per 12 feet horizontal?","responseType":"yes_no","weight":10},{"code":"13","prompt":"Where exiting is through frameless/glass exit doors, are the doors fully tempered and meeting human-impact safety requirements?","responseType":"yes_no","weight":10}]},{"title":"Exit Doors","items":[{"code":"1","prompt":"Are doors required to serve as exits designed so the way of exit travel is obvious and direct?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Are windows that could be mistaken for exit doors made inaccessible by barriers or railings?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Are exit doors openable from the direction of exit travel without a key or special knowledge/effort while the building is occupied?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Is a revolving, sliding or overhead door prohibited from serving as a required exit door?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Where panic hardware is installed on a required exit door, does it open with a force of 15 pounds or less in the direction of exit travel?","responseType":"yes_no","weight":10},{"code":"6","prompt":"Are doors on cold storage rooms fitted with an inside release that opens the door even if padlocked/locked outside?","responseType":"yes_no","weight":10},{"code":"7","prompt":"Where exit doors open directly onto a street/alley/vehicle area, are adequate barriers and warnings provided?","responseType":"yes_no","weight":10},{"code":"8","prompt":"Are doors that swing both ways between high-traffic rooms fitted with viewing panels?","responseType":"yes_no","weight":10}]},{"title":"Environmental Controls","items":[{"code":"1","prompt":"Are all work areas properly illuminated?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Are employees instructed in proper first aid and other emergency procedures?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Are hazardous substances identified that may cause harm by inhalation, ingestion, skin absorption or contact?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Are employees aware of the hazards of chemicals they may be exposed to (ammonia, chlorine, epoxies, caustics, etc.)?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Is employee exposure to chemicals in the workplace kept within acceptable levels?","responseType":"yes_no","weight":10},{"code":"6","prompt":"Can a less harmful method or product be used?","responseType":"yes_no","weight":10},{"code":"7","prompt":"Is the work area’s ventilation system appropriate for the work performed?","responseType":"yes_no","weight":10},{"code":"8","prompt":"Are spray painting operations done in spray rooms/booths with an appropriate exhaust system?","responseType":"yes_no","weight":10},{"code":"9","prompt":"Is employee exposure to welding fumes controlled by ventilation, respirators, exposure time or other means?","responseType":"yes_no","weight":10},{"code":"10","prompt":"Are welders and nearby workers provided with flash shields during welding operations?","responseType":"yes_no","weight":10},{"code":"11","prompt":"If forklifts/vehicles are used in enclosed areas, are carbon monoxide levels kept below the maximum acceptable concentration?","responseType":"yes_no","weight":10},{"code":"12","prompt":"Has it been determined that noise levels in the facilities are within acceptable levels?","responseType":"yes_no","weight":10},{"code":"13","prompt":"Are engineering controls used to reduce excessive noise levels?","responseType":"yes_no","weight":10},{"code":"14","prompt":"Are proper precautions taken when handling asbestos and other fibrous materials?","responseType":"yes_no","weight":10},{"code":"15","prompt":"Are caution labels and signs used to warn of asbestos?","responseType":"yes_no","weight":10},{"code":"16","prompt":"Are wet methods used, when practicable, to prevent emission of airborne asbestos fibres, silica dust and similar hazards?","responseType":"yes_no","weight":10},{"code":"17","prompt":"Is vacuuming with appropriate equipment used rather than blowing or sweeping dust, whenever possible?","responseType":"yes_no","weight":10},{"code":"18","prompt":"Are grinders, saws and other dust-producing machines vented to an industrial collector or central exhaust system?","responseType":"yes_no","weight":10},{"code":"19","prompt":"Are local exhaust ventilation systems designed and operating properly, with ducts free of obstructions and belts not slipping?","responseType":"yes_no","weight":10},{"code":"20","prompt":"Is personal protective equipment provided, used and maintained wherever required?","responseType":"yes_no","weight":10},{"code":"21","prompt":"Are there written SOPs for the selection and use of respirators where needed?","responseType":"yes_no","weight":10},{"code":"22","prompt":"Are restrooms and washrooms kept clean and sanitary?","responseType":"yes_no","weight":10},{"code":"23","prompt":"Is all water provided for drinking, washing and cooking potable?","responseType":"yes_no","weight":10},{"code":"24","prompt":"Are outlets for non-potable water clearly identified?","responseType":"yes_no","weight":10},{"code":"25","prompt":"Are employees’ physical capacities assessed before assignment to jobs requiring heavy work?","responseType":"yes_no","weight":10},{"code":"26","prompt":"Are employees instructed in the proper manner of lifting heavy objects?","responseType":"yes_no","weight":10},{"code":"27","prompt":"Where heat is a problem, are fixed work areas provided with spot cooling or air conditioning?","responseType":"yes_no","weight":10},{"code":"28","prompt":"Are employees screened before assignment to high-heat areas for susceptibility to adverse reaction?","responseType":"yes_no","weight":10},{"code":"29","prompt":"Are employees exposed to traffic hazards required to wear bright-coloured (traffic orange) warning vests?","responseType":"yes_no","weight":10},{"code":"30","prompt":"Are exhaust stacks and air intakes positioned so contaminated air will not be recirculated within an enclosed area?","responseType":"yes_no","weight":10},{"code":"31","prompt":"Is equipment producing ultra-violet radiation properly shielded?","responseType":"yes_no","weight":10}]},{"title":"Flammable & Combustible Materials","items":[{"code":"1","prompt":"Are combustible scrap, debris and waste materials (e.g. oily rags) stored in covered metal receptacles and removed from the worksite promptly?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Is proper storage practiced to minimise the risk of fire, including spontaneous combustion?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Are approved containers and tanks used for storage and handling of flammable/combustible liquids?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Are all connections on drums and combustible liquid piping vapor- and liquid-tight?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Are flammable liquids kept in closed containers when not in use?","responseType":"yes_no","weight":10},{"code":"6","prompt":"Are bulk drums of flammable liquids grounded and bonded to containers during dispensing?","responseType":"yes_no","weight":10},{"code":"7","prompt":"Do storage rooms for flammable/combustible liquids have explosion-proof lights?","responseType":"yes_no","weight":10},{"code":"8","prompt":"Do storage rooms for flammable/combustible liquids have mechanical or gravity ventilation?","responseType":"yes_no","weight":10},{"code":"9","prompt":"Is liquefied petroleum gas stored, handled and used per safe practices and standards?","responseType":"yes_no","weight":10},{"code":"10","prompt":"Are liquefied petroleum storage tanks guarded to prevent vehicle damage?","responseType":"yes_no","weight":10},{"code":"11","prompt":"Are solvent wastes and flammable liquids kept in fire-resistant covered containers until removed from the worksite?","responseType":"yes_no","weight":10},{"code":"12","prompt":"Is vacuuming used rather than blowing or sweeping combustible dust, whenever possible?","responseType":"yes_no","weight":10},{"code":"13","prompt":"Are fire separators placed between stacked containers of combustibles/flammables to assure support and stability?","responseType":"yes_no","weight":10},{"code":"14","prompt":"Are fuel gas cylinders and oxygen cylinders separated by distance or fire-resistant barriers while in storage?","responseType":"yes_no","weight":10},{"code":"15","prompt":"Are fire extinguishers selected and provided for the material classes present (A/B/C)?","responseType":"yes_no","weight":10},{"code":"16","prompt":"If a Halon 1301 extinguisher is used, can employees evacuate within its specified time?","responseType":"yes_no","weight":10},{"code":"17","prompt":"Are appropriate fire extinguishers mounted within 75 feet of outside flammable-liquid areas and within 10 feet of inside storage areas?","responseType":"yes_no","weight":10},{"code":"18","prompt":"Is transfer/withdrawal of flammable or combustible liquids performed by trained personnel?","responseType":"yes_no","weight":10},{"code":"19","prompt":"Are fire extinguishers mounted so employees travel no more than 75 feet for a class \"A\" fire or 50 feet for a class \"B\" fire?","responseType":"yes_no","weight":10},{"code":"20","prompt":"Are employees trained in the use of fire extinguishers?","responseType":"yes_no","weight":10},{"code":"21","prompt":"Are extinguishers free from obstruction or blockage?","responseType":"yes_no","weight":10},{"code":"22","prompt":"Are all extinguishers serviced, maintained and tagged at intervals not exceeding one year?","responseType":"yes_no","weight":10},{"code":"23","prompt":"Are all extinguishers fully charged and in their designated places?","responseType":"yes_no","weight":10},{"code":"24","prompt":"Is a record maintained of required monthly extinguisher checks?","responseType":"yes_no","weight":10},{"code":"25","prompt":"Where sprinkler systems are installed, are nozzle heads arranged so water is not sprayed into operating electrical switchboards?","responseType":"yes_no","weight":10},{"code":"26","prompt":"Are \"NO SMOKING\" signs posted where appropriate near flammable/combustible materials?","responseType":"yes_no","weight":10},{"code":"27","prompt":"Are \"NO SMOKING\" signs posted on liquefied petroleum gas tanks?","responseType":"yes_no","weight":10},{"code":"28","prompt":"Are \"NO SMOKING\" rules enforced in flammable-material storage and use areas?","responseType":"yes_no","weight":10},{"code":"29","prompt":"Are safety cans used for dispensing flammable/combustible liquids at point of use?","responseType":"yes_no","weight":10},{"code":"30","prompt":"Are all spills of flammable/combustible liquids cleaned up promptly?","responseType":"yes_no","weight":10},{"code":"31","prompt":"Are storage tanks adequately vented to prevent excessive vacuum/pressure from filling, emptying or temperature changes?","responseType":"yes_no","weight":10},{"code":"32","prompt":"Are storage tanks equipped with emergency venting to relieve excessive pressure from fire exposure?","responseType":"yes_no","weight":10},{"code":"33","prompt":"Are spare portable/butane tanks used by industrial trucks stored per regulations?","responseType":"yes_no","weight":10}]},{"title":"Fire Protection","items":[{"code":"1","prompt":"Is there a fire prevention plan?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Does the plan describe the type of fire protection equipment and/or systems?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Have practices and procedures been established to control potential fire hazards and ignition sources?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Are employees aware of the fire hazards of the materials and processes they are exposed to?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Is the local fire department well acquainted with the facility, its location and specific hazards?","responseType":"yes_no","weight":10},{"code":"6","prompt":"If a fire alarm system exists, is it tested at least annually?","responseType":"yes_no","weight":10},{"code":"7","prompt":"If a fire alarm system exists, is it certified as required?","responseType":"yes_no","weight":10},{"code":"8","prompt":"If interior standpipes and valves exist, are they inspected regularly?","responseType":"yes_no","weight":10},{"code":"9","prompt":"If outside private fire hydrants exist, are they flushed at least once a year on a routine maintenance schedule?","responseType":"yes_no","weight":10},{"code":"10","prompt":"Are fire doors and shutters in good operating condition?","responseType":"yes_no","weight":10},{"code":"11","prompt":"Are fire doors and shutters unobstructed and protected, including their counterweights?","responseType":"yes_no","weight":10},{"code":"12","prompt":"Are fire door and shutter fusible links in place?","responseType":"yes_no","weight":10},{"code":"13","prompt":"Are automatic sprinkler system water control valves, air and water pressures checked as required?","responseType":"yes_no","weight":10},{"code":"14","prompt":"Is maintenance of the automatic sprinkler system assigned to a responsible person or contractor?","responseType":"yes_no","weight":10},{"code":"15","prompt":"Are sprinkler heads protected by metal guards where exposed to physical damage?","responseType":"yes_no","weight":10},{"code":"16","prompt":"Is proper clearance maintained below sprinkler heads?","responseType":"yes_no","weight":10},{"code":"17","prompt":"Are portable fire extinguishers provided in adequate number and type?","responseType":"yes_no","weight":10},{"code":"18","prompt":"Are fire extinguishers mounted in readily accessible locations?","responseType":"yes_no","weight":10},{"code":"19","prompt":"Are fire extinguishers recharged regularly with the inspection tag noted?","responseType":"yes_no","weight":10},{"code":"20","prompt":"Are employees periodically instructed in extinguisher use and fire protection procedures?","responseType":"yes_no","weight":10}]},{"title":"Hazardous Chemical Exposures","items":[{"code":"1","prompt":"Are employees trained in safe handling of hazardous chemicals (acids, caustics, etc.)?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Are employees aware of the hazards of chemicals stored/used in the workplace (acids, bases, caustics, epoxies, phenols)?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Is employee exposure to chemicals kept within acceptable levels?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Are eye wash fountains and safety showers provided where corrosive chemicals are handled?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Are containers such as vats and storage tanks labelled as to their contents?","responseType":"yes_no","weight":10},{"code":"6","prompt":"Are employees required to use PPE (gloves, eye protection, respirators) when handling chemicals?","responseType":"yes_no","weight":10},{"code":"7","prompt":"Are flammable or toxic chemicals kept in closed containers when not in use?","responseType":"yes_no","weight":10},{"code":"8","prompt":"Are chemical piping systems clearly marked as to content?","responseType":"yes_no","weight":10},{"code":"9","prompt":"Where corrosive liquids are handled in open containers, is adequate means available for neutralising/disposing of spills safely?","responseType":"yes_no","weight":10},{"code":"10","prompt":"Are standard operating procedures established and followed for cleaning up chemical spills?","responseType":"yes_no","weight":10},{"code":"11","prompt":"Where needed for emergency use, are respirators stored in a clean, sanitary, convenient location?","responseType":"yes_no","weight":10},{"code":"12","prompt":"Are emergency-use respirators adequate for the various uses they may be needed for?","responseType":"yes_no","weight":10},{"code":"13","prompt":"Are employees prohibited from eating in areas where hazardous chemicals are present?","responseType":"yes_no","weight":10},{"code":"14","prompt":"Is PPE provided, used and maintained whenever necessary?","responseType":"yes_no","weight":10},{"code":"15","prompt":"Are there written SOPs for the selection and use of respirators where needed?","responseType":"yes_no","weight":10},{"code":"16","prompt":"Are employees instructed on correct usage and limitations of respirators under a respirator protection programme?","responseType":"yes_no","weight":10},{"code":"17","prompt":"Are the respirators approved for the particular application?","responseType":"yes_no","weight":10},{"code":"18","prompt":"Are respirators regularly inspected, cleaned, sanitised and maintained?","responseType":"yes_no","weight":10},{"code":"19","prompt":"If hazardous substances are used in processes, is a medical or biological monitoring system in operation?","responseType":"yes_no","weight":10},{"code":"20","prompt":"Are Threshold Limit Values / Permissible Exposure Limits for airborne contaminants known and applied?","responseType":"yes_no","weight":10},{"code":"21","prompt":"Have control procedures (respirators, ventilation, handling practices) been instituted for hazardous materials?","responseType":"yes_no","weight":10},{"code":"22","prompt":"Are hazardous substances handled, whenever possible, in properly designed and exhausted booths or similar locations?","responseType":"yes_no","weight":10},{"code":"23","prompt":"Are dilution or local exhaust ventilation systems used to control dusts, vapours, gases, fumes, smoke, solvents or mists?","responseType":"yes_no","weight":10},{"code":"24","prompt":"Is ventilation equipment provided and operating properly for grinding, buffing, spray painting or vapor degreasing?","responseType":"yes_no","weight":10},{"code":"25","prompt":"Do employees complain of dizziness, headaches, nausea or irritation when using solvents or other chemicals?","responseType":"yes_no","weight":10},{"code":"26","prompt":"Is there a dermatitis problem — do employees complain of skin dryness, irritation or sensitisation?","responseType":"yes_no","weight":10},{"code":"27","prompt":"Has the use of an industrial hygienist or environmental health specialist been considered to evaluate operations?","responseType":"yes_no","weight":10},{"code":"28","prompt":"If internal combustion engines are used, is carbon monoxide kept within acceptable levels?","responseType":"yes_no","weight":10},{"code":"29","prompt":"Is vacuuming used rather than blowing or sweeping dust for clean-up, whenever possible?","responseType":"yes_no","weight":10},{"code":"30","prompt":"Are materials giving off toxic, asphyxiant, suffocating or anaesthetic fumes stored in remote/isolated locations when not in use?","responseType":"yes_no","weight":10}]},{"title":"Hazardous Substances Communication","items":[{"code":"1","prompt":"Is there a list of hazardous substances used in the workplace?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Is there a written hazard communication programme covering MSDS labelling and employee training?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Is responsibility for MSDSs, container labelling and employee training clearly assigned?","responseType":"narrative","weight":10},{"code":"4","prompt":"Is each hazardous-substance container labelled with product identity and hazard warning?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Is a Material Safety Data Sheet readily available for each hazardous substance used?","responseType":"yes_no","weight":10},{"code":"6","prompt":"How are other employers whose employees share the work area informed of hazardous substances present?","responseType":"narrative","weight":10},{"code":"7","prompt":"Is there an employee training programme for hazardous substances?","responseType":"yes_no","weight":10},{"code":"8","prompt":"Does the training explain what an MSDS is and how to use/obtain one?","responseType":"yes_no","weight":10},{"code":"9","prompt":"Does the training cover MSDS contents for each hazardous substance or class of substances?","responseType":"yes_no","weight":10},{"code":"10","prompt":"Does the training explain \"Right to Know\"?","responseType":"yes_no","weight":10},{"code":"11","prompt":"Does the training identify where employees can see the written hazard communication programme and where hazardous substances are present?","responseType":"yes_no","weight":10},{"code":"12","prompt":"Does the training cover the physical and health hazards of substances, detection methods and protective measures?","responseType":"yes_no","weight":10},{"code":"13","prompt":"Does the training cover details of the hazard communication programme, including labelling and MSDS use?","responseType":"yes_no","weight":10},{"code":"14","prompt":"Does the training cover how employees are informed of hazards from non-routine tasks and unlabelled pipes?","responseType":"yes_no","weight":10}]},{"title":"Electrical","items":[{"code":"1","prompt":"Are workplace electricians familiar with the applicable electrical safety orders?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Is compliance with the applicable electrical code specified for all contract electrical work?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Are employees required to promptly report obvious electrical hazards to life or property?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Are employees instructed to make preliminary inspections/tests before starting work on electrical equipment or lines?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Are switches opened, locked-out and tagged whenever electrical equipment/lines are serviced, maintained or adjusted?","responseType":"yes_no","weight":10},{"code":"6","prompt":"Are portable electrical tools and equipment grounded or double-insulated?","responseType":"yes_no","weight":10},{"code":"7","prompt":"Are electrical appliances (vacuum cleaners, polishers, vending machines) grounded?","responseType":"yes_no","weight":10},{"code":"8","prompt":"Do extension cords in use have a grounding conductor?","responseType":"yes_no","weight":10},{"code":"9","prompt":"Are multiple plug adapters prohibited?","responseType":"yes_no","weight":10},{"code":"10","prompt":"Are ground-fault circuit interrupters installed on temporary circuits at construction/demolition/alteration/excavation locations?","responseType":"yes_no","weight":10},{"code":"11","prompt":"Are all temporary circuits protected by suitable disconnecting switches or plug connectors at the junction with permanent wiring?","responseType":"yes_no","weight":10},{"code":"12","prompt":"Is exposed wiring/cords with frayed or deteriorated insulation repaired or replaced promptly?","responseType":"yes_no","weight":10},{"code":"13","prompt":"Are flexible cords and cables free of splices or taps?","responseType":"yes_no","weight":10},{"code":"14","prompt":"Are clamps or securing means provided on flexible cords/cables at plugs, receptacles, tools and equipment?","responseType":"yes_no","weight":10},{"code":"15","prompt":"Are all cord, cable and raceway connections intact and secure?","responseType":"yes_no","weight":10},{"code":"16","prompt":"In wet or damp locations, are electrical tools and equipment appropriate for the location or otherwise protected?","responseType":"yes_no","weight":10},{"code":"17","prompt":"Is the location of power lines and cables determined before digging, drilling or similar work begins?","responseType":"yes_no","weight":10},{"code":"18","prompt":"Are metal measuring tapes/ropes/handlines with metallic thread prohibited near energized equipment or circuit conductors?","responseType":"yes_no","weight":10},{"code":"19","prompt":"Is the use of metal ladders prohibited where the ladder or user could contact energized parts?","responseType":"yes_no","weight":10},{"code":"20","prompt":"Are disconnecting switches and circuit breakers labelled to indicate their use or equipment served?","responseType":"yes_no","weight":10},{"code":"21","prompt":"Are disconnecting means always opened before fuses are replaced?","responseType":"yes_no","weight":10},{"code":"22","prompt":"Do interior wiring systems include provisions for grounding metal parts of raceways, equipment and enclosures?","responseType":"yes_no","weight":10},{"code":"23","prompt":"Are all electrical raceways and enclosures securely fastened in place?","responseType":"yes_no","weight":10},{"code":"24","prompt":"Are all energized parts of electrical circuits and equipment guarded against accidental contact?","responseType":"yes_no","weight":10},{"code":"25","prompt":"Is sufficient access and working space maintained about electrical equipment for safe operation and maintenance?","responseType":"yes_no","weight":10},{"code":"26","prompt":"Are unused openings in electrical enclosures and fittings closed with appropriate covers, plugs or plates?","responseType":"yes_no","weight":10},{"code":"27","prompt":"Are electrical enclosures (switches, receptacles, junction boxes) provided with tight-fitting covers or plates?","responseType":"yes_no","weight":10},{"code":"28","prompt":"Are disconnecting switches for motors over two horsepower rated to open the circuit without exploding when stalled?","responseType":"yes_no","weight":10},{"code":"29","prompt":"Is low voltage protection provided on motor control devices where inadvertent starting could cause injury?","responseType":"yes_no","weight":10},{"code":"30","prompt":"Is each motor disconnecting switch or circuit breaker located within sight of the motor control device?","responseType":"yes_no","weight":10},{"code":"31","prompt":"Is the controller for each motor over two horsepower rated equal to or above the motor’s horsepower?","responseType":"yes_no","weight":10},{"code":"32","prompt":"Are employees who regularly work on or near energized equipment instructed in CPR?","responseType":"yes_no","weight":10},{"code":"33","prompt":"Are employees prohibited from working alone on energized lines or equipment over 600 volts?","responseType":"yes_no","weight":10}]},{"title":"Noise","items":[{"code":"1","prompt":"Are there areas where continuous noise levels exceed 85 dBA?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Are noise levels measured using a sound level meter or octave band analyzer, with records kept?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Has isolating noisy machinery from the rest of the operation been tried?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Have engineering controls been used to reduce excessive noise levels?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Where engineering controls are not feasible, are administrative controls (e.g. worker rotation) used to minimise exposure?","responseType":"yes_no","weight":10},{"code":"6","prompt":"Is there an ongoing preventive health programme educating employees on safe noise levels and use of personal protection?","responseType":"yes_no","weight":10},{"code":"7","prompt":"Is the training repeated annually for employees exposed to continuous noise above 85 dBA?","responseType":"yes_no","weight":10},{"code":"8","prompt":"Have work areas where noise makes voice communication difficult been identified and posted?","responseType":"yes_no","weight":10},{"code":"9","prompt":"Is approved hearing protective equipment available to every employee in areas exceeding 85 dBA?","responseType":"yes_no","weight":10},{"code":"10","prompt":"If ear protectors are used, are employees properly fitted and instructed in their use and care?","responseType":"yes_no","weight":10},{"code":"11","prompt":"Are employees exposed to continuous noise above 85 dBA given periodic audiometric testing?","responseType":"yes_no","weight":10}]},{"title":"Fueling","items":[{"code":"1","prompt":"Is it prohibited to fuel an internal combustion engine with a flammable liquid while the engine is running?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Are fueling operations conducted so spillage likelihood is minimal?","responseType":"yes_no","weight":10},{"code":"3","prompt":"When spillage occurs, is fuel cleaned up/evaporated or vapors controlled before restarting the engine?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Are fuel tank caps replaced and secured before starting the engine?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Is there always metal contact between container and fuel tank during fueling?","responseType":"yes_no","weight":10},{"code":"6","prompt":"Are fueling hoses of a type designed to handle the specific fuel?","responseType":"yes_no","weight":10},{"code":"7","prompt":"Is it prohibited to handle or transfer gasoline in open containers?","responseType":"yes_no","weight":10},{"code":"8","prompt":"Are open lights, flames, or sparking/arcing equipment prohibited near fueling operations?","responseType":"yes_no","weight":10},{"code":"9","prompt":"Is smoking prohibited in the vicinity of fueling operations?","responseType":"yes_no","weight":10},{"code":"10","prompt":"Are fueling operations prohibited in buildings/enclosed areas not specifically ventilated for the purpose?","responseType":"yes_no","weight":10},{"code":"11","prompt":"Where fueling is via gravity flow, are the nozzles self-closing?","responseType":"yes_no","weight":10}]},{"title":"Identification of Piping Systems","items":[{"code":"1","prompt":"Where non-potable water is piped, are outlets/taps posted to warn against drinking, washing or personal use?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Are above-ground hazardous-substance pipelines identified at points where confusion could introduce hazards?","responseType":"yes_no","weight":10},{"code":"3","prompt":"When pipelines are colour-painted, are all visible parts of the line identified?","responseType":"yes_no","weight":10},{"code":"4","prompt":"When pipelines use colour bands/tapes, are they at reasonable intervals and at each outlet/valve/connection?","responseType":"yes_no","weight":10},{"code":"5","prompt":"When pipelines are identified by colour, is the colour code posted where confusion could introduce hazards?","responseType":"yes_no","weight":10},{"code":"6","prompt":"When pipeline contents are identified by name/abbreviation, is the information readily visible near each valve/outlet?","responseType":"yes_no","weight":10},{"code":"7","prompt":"When hazardous-substance pipelines use tags, are the tags durable, clearly legible and installed at each valve/outlet?","responseType":"yes_no","weight":10},{"code":"8","prompt":"When pipelines are heated by electricity, steam or another source, are suitable warning signs/tags placed at serviceable parts?","responseType":"yes_no","weight":10}]},{"title":"Material Handling","items":[{"code":"1","prompt":"Is there safe clearance for equipment through aisles and doorways?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Are aisleways designated, permanently marked, and kept clear for unhindered passage?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Are motorised vehicles and mechanised equipment inspected daily or prior to use?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Are vehicles shut off and brakes set prior to loading or unloading?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Are stacked containers of combustibles/flammables always separated by sufficient dunnage for stability?","responseType":"yes_no","weight":10},{"code":"6","prompt":"Are dock boards (bridge plates) used when loading/unloading between vehicles and docks?","responseType":"yes_no","weight":10},{"code":"7","prompt":"Are trucks and trailers secured from movement during loading and unloading?","responseType":"yes_no","weight":10},{"code":"8","prompt":"Are dock plates and loading ramps built and maintained to support the imposed loading?","responseType":"yes_no","weight":10},{"code":"9","prompt":"Are hand trucks maintained in safe operating condition?","responseType":"yes_no","weight":10},{"code":"10","prompt":"Are chutes equipped with sideboards of sufficient height to prevent materials falling off?","responseType":"yes_no","weight":10},{"code":"11","prompt":"Are chutes and gravity roller sections firmly placed or secured to prevent displacement?","responseType":"yes_no","weight":10},{"code":"12","prompt":"At the delivery end of rollers or chutes, are provisions made to brake the movement of handled materials?","responseType":"yes_no","weight":10},{"code":"13","prompt":"Are pallets usually inspected before being loaded or moved?","responseType":"yes_no","weight":10},{"code":"14","prompt":"Are hooks with safety latches or similar arrangements used when hoisting materials to prevent slings slipping off?","responseType":"yes_no","weight":10},{"code":"15","prompt":"Are securing chains, ropes, chokers or slings adequate for the job?","responseType":"yes_no","weight":10},{"code":"16","prompt":"When hoisting material/equipment, are provisions made to ensure no one passes under suspended loads?","responseType":"yes_no","weight":10},{"code":"17","prompt":"Are Material Safety Data Sheets available to employees handling hazardous substances?","responseType":"yes_no","weight":10}]},{"title":"Transporting Employees & Materials","items":[{"code":"1","prompt":"Do employees who operate vehicles on public thoroughfares hold valid operator licences?","responseType":"yes_no","weight":10},{"code":"2","prompt":"When 7+ employees are regularly transported, is the operator’s licence appropriate for the vehicle class?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Is each van/bus/truck used to transport employees equipped with an adequate number of seats?","responseType":"yes_no","weight":10},{"code":"4","prompt":"When employees are transported by truck, are provisions made to prevent falling from the vehicle?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Are transport vehicles equipped with lamps, brakes, horns, mirrors, windshields and turn signals in good repair?","responseType":"yes_no","weight":10},{"code":"6","prompt":"Are transport vehicles fitted with handrails, steps, stirrups or similar for safe mounting/dismounting?","responseType":"yes_no","weight":10},{"code":"7","prompt":"Are employee transport vehicles equipped at all times with at least two reflective flares?","responseType":"yes_no","weight":10},{"code":"8","prompt":"Is a fully charged fire extinguisher (at least 4 B:C rating) maintained in each employee transport vehicle?","responseType":"yes_no","weight":10},{"code":"9","prompt":"When sharp-edged cutting tools are carried in passenger compartments, are they in closed, secured boxes/containers?","responseType":"yes_no","weight":10},{"code":"10","prompt":"Are employees prohibited from riding on top of a load that can shift, topple or become unstable?","responseType":"yes_no","weight":10}]},{"title":"Control of Harmful Substances by Ventilation","items":[{"code":"1","prompt":"Is the volume and velocity of air in each exhaust system sufficient to gather and convey contaminants to disposal?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Are exhaust inlets, ducts and plenums designed and supported to prevent collapse or failure?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Are clean-out ports or doors provided at intervals not exceeding 12 feet in horizontal exhaust duct runs?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Where two or more operations share an exhaust system, could the combination of substances create a fire/explosion/reaction hazard in the duct?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Is adequate makeup air provided to areas where exhaust systems are operating?","responseType":"yes_no","weight":10},{"code":"6","prompt":"Is the makeup-air intake located so only clean, contaminant-free air enters the work environment?","responseType":"yes_no","weight":10},{"code":"7","prompt":"Where two or more ventilation systems serve a work area, does one avoid offsetting the function of the other?","responseType":"yes_no","weight":10}]},{"title":"Sanitizing Equipment & Clothing","items":[{"code":"1","prompt":"Is required PPE or clothing of a type that can be easily cleaned and disinfected?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Are employees prohibited from interchanging PPE/clothing unless properly cleaned?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Are machines/equipment that handle injurious materials cleaned/decontaminated before overhaul or storage?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Are employees prohibited from smoking or eating where injurious contaminants are present?","responseType":"yes_no","weight":10},{"code":"5","prompt":"When changing into protective clothing, is a clean changeroom with separate storage for street/protective clothing provided?","responseType":"yes_no","weight":10},{"code":"6","prompt":"Are employees required to shower and wash hair as soon as possible after known contact with a carcinogen?","responseType":"yes_no","weight":10},{"code":"7","prompt":"When equipment/materials are moved into or out of a carcinogen-regulated area, is contamination of other areas prevented?","responseType":"yes_no","weight":10}]},{"title":"Confined Spaces","items":[{"code":"1","prompt":"Are confined spaces thoroughly emptied of corrosive or hazardous substances before entry?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Before entry, are lines containing inert, toxic, flammable or corrosive materials valved off, blanked or disconnected?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Are impellers, agitators or other moving equipment inside confined spaces locked-out if they present a hazard?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Is natural or mechanical ventilation provided prior to confined-space entry?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Before entry, are atmospheric tests performed for oxygen deficiency, toxic substances and explosive concentrations?","responseType":"yes_no","weight":10},{"code":"6","prompt":"Is adequate illumination provided for work performed in the confined space?","responseType":"yes_no","weight":10},{"code":"7","prompt":"Is the atmosphere inside the confined space frequently tested or continuously monitored during work?","responseType":"yes_no","weight":10},{"code":"8","prompt":"Is a standby employee assigned outside the confined space to watch work, sound an alarm and render assistance?","responseType":"yes_no","weight":10},{"code":"9","prompt":"Are the standby employee and others prohibited from entering without lifelines/respiratory equipment if there is doubt about an emergency’s cause?","responseType":"yes_no","weight":10},{"code":"10","prompt":"In addition to the standby employee, is at least one other trained rescuer in the vicinity?","responseType":"yes_no","weight":10},{"code":"11","prompt":"Are all rescuers appropriately trained and using approved, recently inspected equipment?","responseType":"yes_no","weight":10},{"code":"12","prompt":"Does rescue equipment allow for lifting employees vertically from a top opening?","responseType":"yes_no","weight":10},{"code":"13","prompt":"Are personnel trained in First Aid and CPR immediately available?","responseType":"yes_no","weight":10},{"code":"14","prompt":"Is there an effective communication system whenever respiratory equipment is used and the worker is out of sight of the standby person?","responseType":"yes_no","weight":10},{"code":"15","prompt":"Is approved respiratory equipment required if the confined-space atmosphere cannot be made acceptable?","responseType":"yes_no","weight":10},{"code":"16","prompt":"Is all portable electrical equipment used inside confined spaces grounded/insulated or fitted with ground-fault protection?","responseType":"yes_no","weight":10},{"code":"17","prompt":"Before gas welding/burning in a confined space, are hoses checked for leaks and the area tested for explosive atmosphere before each entry with a lit torch?","responseType":"yes_no","weight":10},{"code":"18","prompt":"If oxygen-consuming equipment is used in a confined space, is sufficient air provided to keep oxygen concentration above 19.5%?","responseType":"yes_no","weight":10},{"code":"19","prompt":"Whenever combustion-type equipment is used in a confined space, are exhaust gases vented outside the enclosure?","responseType":"yes_no","weight":10},{"code":"20","prompt":"Is each confined space checked for decaying vegetation or animal matter that may produce methane?","responseType":"yes_no","weight":10},{"code":"21","prompt":"Is the confined space checked for possible industrial waste containing toxic properties?","responseType":"yes_no","weight":10},{"code":"22","prompt":"If the confined space is below ground near vehicle traffic, could vehicle exhaust or carbon monoxide enter the space?","responseType":"yes_no","weight":10},{"code":"23","prompt":"Do all drying spaces have adequate ventilation?","responseType":"yes_no","weight":10}]},{"title":"Emergency Action Plan","items":[{"code":"1","prompt":"Is an emergency action plan required and in place?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Does the emergency action plan comply with the applicable regulatory requirements?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Have emergency escape procedures and routes been developed and communicated to all employees?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Do employees who remain to operate critical operations before evacuating know the proper procedures?","responseType":"yes_no","weight":10},{"code":"5","prompt":"Is the employee alarm system for emergency action recognisable and perceptible above ambient conditions?","responseType":"yes_no","weight":10},{"code":"6","prompt":"Are alarm systems properly maintained and tested regularly?","responseType":"yes_no","weight":10},{"code":"7","prompt":"Is the emergency action plan reviewed and revised periodically?","responseType":"yes_no","weight":10},{"code":"8","prompt":"Do employees know their responsibilities for reporting emergencies?","responseType":"yes_no","weight":10},{"code":"9","prompt":"Do employees know their responsibilities during an emergency?","responseType":"yes_no","weight":10},{"code":"10","prompt":"Do employees know their responsibilities for conducting rescue and medical duties?","responseType":"yes_no","weight":10}]}]}'::jsonb WHERE code = 'hazard_safety';


-- >>>>>>>>>> 20260810130000_missing_embed_fks.sql
-- =============================================================================
-- DDSE Migration: Foreign keys required for PostgREST resource embedding
--
-- PostgREST only auto-detects embeddable relationships (the `table(cols)`
-- nested-select syntax used throughout supabase/functions) via real foreign
-- key constraints — it will not infer them from application logic alone, and
-- silently drops or errors on the embed otherwise. Several columns were being
-- joined as if they were FKs without ever having the constraint, which
-- silently broke: inspection question/score review (get-inspection-detail),
-- completion-percent calculation (list-inspections), the scoring engine
-- itself defaulting every response to weight=1 instead of its real item
-- weight (save-inspection-response), review comment author display, and the
-- admin registration-approval queue (blank names/service numbers).
-- =============================================================================

ALTER TABLE public.inspection_responses
  ADD CONSTRAINT inspection_responses_item_id_fkey
  FOREIGN KEY (item_id) REFERENCES public.inspection_items(id) ON DELETE CASCADE;

ALTER TABLE public.review_comments
  ADD CONSTRAINT review_comments_user_id_profile_fkey
  FOREIGN KEY (user_id) REFERENCES public.user_profiles(id);

ALTER TABLE public.registration_approvals
  ADD CONSTRAINT registration_approvals_user_id_profile_fkey
  FOREIGN KEY (user_id) REFERENCES public.user_profiles(id);


-- >>>>>>>>>> 20260810140000_audit_logs.sql
-- =============================================================================
-- DDSE Migration: audit_logs table
--
-- The frontend audit trail (src/services/auditLogger.ts, AuditLogPage,
-- observability health check) has always written/read `public.audit_logs`,
-- but the table was never created in any migration — every write 404'd
-- (silently swallowed by the caller's try/catch, but visible as a console
-- error on effectively every page load once a user is signed in).
-- =============================================================================

CREATE TABLE IF NOT EXISTS public.audit_logs (
  id          uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  action      text        NOT NULL,
  actor_id    uuid        REFERENCES auth.users(id),
  actor_role  text,
  entity_type text,
  entity_id   text,
  metadata    jsonb       NOT NULL DEFAULT '{}'::jsonb,
  status      text        NOT NULL DEFAULT 'success' CHECK (status IN ('success', 'failure')),
  created_at  timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_audit_logs_action     ON public.audit_logs(action);
CREATE INDEX IF NOT EXISTS idx_audit_logs_actor_role ON public.audit_logs(actor_role);
CREATE INDEX IF NOT EXISTS idx_audit_logs_created_at ON public.audit_logs(created_at DESC);

ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;

-- Any authenticated user may append audit events (fire-and-forget trail of
-- their own actions); only elevated roles may read the trail.
CREATE POLICY audit_logs_insert ON public.audit_logs
  FOR INSERT WITH CHECK (auth.uid() IS NOT NULL);

CREATE POLICY audit_logs_read ON public.audit_logs
  FOR SELECT USING (public.is_admin_or_above());


-- >>>>>>>>>> 20260812090000_project_creation.sql
-- =============================================================================
-- DDSE Migration: Project creation fields + document storage bucket
--
-- The "New Project" button in ProjectsPage.tsx had no handler at all. Adding
-- the fields and storage needed for a real create-project flow: a short
-- "reason" for opening the project and a longer free-text "summary", plus a
-- dedicated storage bucket for the BOQ/permit/report documents already
-- modeled by public.project_documents but never given anywhere to land.
-- =============================================================================

ALTER TABLE public.projects
  ADD COLUMN IF NOT EXISTS reason  text,
  ADD COLUMN IF NOT EXISTS summary text;

COMMENT ON COLUMN public.projects.reason  IS 'Why this project is being opened.';
COMMENT ON COLUMN public.projects.summary IS 'Free-text summary of the full project.';

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'project-documents',
  'project-documents',
  false,
  26214400, -- 25MB
  ARRAY['application/pdf',
        'application/msword',
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document']
)
ON CONFLICT (id) DO NOTHING;

CREATE POLICY project_documents_storage_read ON storage.objects
  FOR SELECT USING (bucket_id = 'project-documents' AND auth.uid() IS NOT NULL);

CREATE POLICY project_documents_storage_insert ON storage.objects
  FOR INSERT WITH CHECK (bucket_id = 'project-documents' AND auth.uid() IS NOT NULL);


-- >>>>>>>>>> 20260813090000_inspection_review_question_split.sql
-- =============================================================================
-- DDSE Migration: inspection review decisions + super-admin question templates
-- =============================================================================

ALTER TABLE public.modules
  ADD COLUMN IF NOT EXISTS template jsonb NOT NULL DEFAULT '{"sections":[]}'::jsonb,
  ADD COLUMN IF NOT EXISTS version integer NOT NULL DEFAULT 1,
  ADD COLUMN IF NOT EXISTS updated_at timestamptz DEFAULT now();

DROP POLICY IF EXISTS modules_super_admin_update ON public.modules;
CREATE POLICY modules_super_admin_update ON public.modules
  FOR UPDATE USING (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
        AND (up.is_platform_owner = true OR up.role_code IN ('platform_owner', 'super_admin'))
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
        AND (up.is_platform_owner = true OR up.role_code IN ('platform_owner', 'super_admin'))
    )
  );

ALTER TABLE public.inspections
  DROP CONSTRAINT IF EXISTS inspections_status_check;

ALTER TABLE public.inspections
  ADD CONSTRAINT inspections_status_check CHECK (
    status IN (
      'draft',
      'in_progress',
      'submitted',
      'under_review',
      'approved',
      'completed',
      'rejected',
      'correction_required'
    )
  );


-- >>>>>>>>>> 20260818000001_template_edit_grant.sql
-- Add persistent edit-grant flag for module templates
ALTER TABLE public.modules
  ADD COLUMN IF NOT EXISTS template_edit_granted boolean DEFAULT false,
  ADD COLUMN IF NOT EXISTS template_edit_granted_by uuid NULL,
  ADD COLUMN IF NOT EXISTS template_edit_granted_at timestamptz NULL;

-- Optional index to quickly find modules with grants
CREATE INDEX IF NOT EXISTS idx_modules_template_edit_granted ON public.modules (template_edit_granted);


-- >>>>>>>>>> 20260824090000_report_review_note.sql
-- declineReport() has always written a `review_note` column that never existed,
-- so every report decline has been failing with an "unknown column" error.
ALTER TABLE public.reports
  ADD COLUMN IF NOT EXISTS review_note text NULL;


-- >>>>>>>>>> 20260831120000_personnel_admin_actions.sql
-- =============================================================================
-- DDSE Migration: Personnel roster — full details + super-admin actions
--
-- Fixes:
--  1. `rank_code`, `email`, `phone_number` were collected at registration but
--     never persisted to user_profiles (only buried in unreadable auth
--     metadata) — the client-side PlatformUser type and listPersonnel() query
--     already expected these columns; they were simply never added.
--  2. `status` CHECK constraint didn't allow 'deleted', so the existing
--     softDeletePersonnel() helper would fail on every call.
--  3. No column existed to support "flag personnel for review".
--  4. user_profiles_admin_update RLS policy only allowed is_platform_owner=true
--     to update any profile — role_code = 'super_admin' alone could not
--     freeze/flag/delete anyone else's profile.
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 1. Add missing detail + flag columns
-- ---------------------------------------------------------------------------
alter table public.user_profiles
  add column if not exists rank_code     text,
  add column if not exists email         text,
  add column if not exists phone_number  text,
  add column if not exists flagged       boolean not null default false,
  add column if not exists flagged_reason text,
  add column if not exists flagged_at    timestamptz,
  add column if not exists flagged_by    uuid references auth.users(id) on delete set null;

comment on column public.user_profiles.rank_code      is 'Military rank code, set at registration.';
comment on column public.user_profiles.email           is 'Real contact email (distinct from the internal auth alias).';
comment on column public.user_profiles.phone_number     is 'Contact phone number, set at registration.';
comment on column public.user_profiles.flagged          is 'Flagged for review by an admin/super-admin.';
comment on column public.user_profiles.flagged_reason   is 'Free-text reason recorded when flagging a profile.';

-- ---------------------------------------------------------------------------
-- 2. Backfill existing rows from auth.users metadata (one-time, idempotent)
-- ---------------------------------------------------------------------------
update public.user_profiles up
set rank_code    = coalesce(up.rank_code,    au.raw_user_meta_data->>'rankCode'),
    email        = coalesce(up.email,        au.raw_user_meta_data->>'email'),
    phone_number = coalesce(up.phone_number, au.raw_user_meta_data->>'phoneNumber')
from auth.users au
where au.id = up.id
  and (up.rank_code is null or up.email is null or up.phone_number is null);

-- ---------------------------------------------------------------------------
-- 3. Persist rank/email/phone for future signups too
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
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
    phone_number
  )
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data->>'fullName', NEW.raw_user_meta_data->>'full_name', 'New User'),
    COALESCE(NEW.raw_user_meta_data->>'serviceNumber', split_part(NEW.email, '@', 1)),
    COALESCE(NEW.raw_user_meta_data->>'roleCode', 'base_soldier'),
    COALESCE(NEW.raw_user_meta_data->>'directorateCode', 'unassigned'),
    'pending',
    false,
    NEW.raw_user_meta_data->>'rankCode',
    NEW.raw_user_meta_data->>'email',
    NEW.raw_user_meta_data->>'phoneNumber'
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$;

-- ---------------------------------------------------------------------------
-- 4. Allow 'deleted' as a valid status (matches the existing soft-delete
--    helper's intent, which previously violated this constraint on every call)
-- ---------------------------------------------------------------------------
DO $$
DECLARE
  con record;
BEGIN
  FOR con IN
    SELECT conname FROM pg_constraint
    WHERE conrelid = 'public.user_profiles'::regclass
      AND contype = 'c'
      AND pg_get_constraintdef(oid) ILIKE '%status%'
  LOOP
    EXECUTE format('ALTER TABLE public.user_profiles DROP CONSTRAINT %I', con.conname);
  END LOOP;
END $$;

ALTER TABLE public.user_profiles
  ADD CONSTRAINT user_profiles_status_check
  CHECK (status IN ('active', 'inactive', 'pending', 'suspended', 'deleted'));

-- ---------------------------------------------------------------------------
-- 5. Widen the admin-update policy: super_admin (by role, not just the
--    is_platform_owner escape hatch) can now freeze/flag/delete personnel.
--    Reuses my_role_code() (SECURITY DEFINER, defined in
--    20260530000001_production_remediation.sql) to avoid RLS self-recursion.
-- ---------------------------------------------------------------------------
DROP POLICY IF EXISTS user_profiles_admin_update ON public.user_profiles;
CREATE POLICY user_profiles_admin_update ON public.user_profiles
  FOR UPDATE USING (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid() AND up.is_platform_owner = true
    )
    OR public.my_role_code() = 'super_admin'
  );


-- >>>>>>>>>> 20260909100000_corrective_action_integrity.sql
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


-- >>>>>>>>>> 20260909110000_restore_superadmin_bootstrap.sql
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


-- >>>>>>>>>> 20260909120000_broadcasts_table.sql
-- =============================================================================
-- DDSE Migration: Create the missing broadcasts table
--
-- src/services/broadcastService.ts has always called .from('broadcasts'),
-- but that table was never created in any prior migration — only the child
-- broadcast_acknowledgements table exists (storing broadcast_id as a loose
-- text field, not an FK, which is itself evidence the parent was never
-- built). Every real insert/select against 'broadcasts' has always failed
-- and been silently swallowed by a try/catch that falls back to hardcoded
-- mock data while still reporting success to the publisher — the Broadcast
-- feature has never actually persisted anything in production.
-- =============================================================================

CREATE TABLE IF NOT EXISTS public.broadcasts (
  id                  uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  subject             text        NOT NULL,
  body                text        NOT NULL,
  priority            text        NOT NULL DEFAULT 'NORMAL'
                                   CHECK (priority IN ('URGENT', 'NORMAL', 'ROUTINE')),
  classification      text        NOT NULL DEFAULT 'UNCLASSIFIED'
                                   CHECK (classification IN ('UNCLASSIFIED', 'RESTRICTED', 'CONFIDENTIAL')),
  target_roles        text[]      NOT NULL DEFAULT '{}',
  target_directorates text[],
  author_id           uuid        REFERENCES auth.users(id),
  author_name         text        NOT NULL,
  author_role         text        NOT NULL,
  status              text        NOT NULL DEFAULT 'active'
                                   CHECK (status IN ('active', 'expired', 'recalled')),
  published_at        timestamptz NOT NULL DEFAULT now(),
  expires_at          timestamptz,
  read_count          integer     NOT NULL DEFAULT 0,
  requires_ack        boolean     NOT NULL DEFAULT false,
  ack_deadline_at     timestamptz,
  created_at          timestamptz DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_broadcasts_published_at ON public.broadcasts(published_at DESC);
CREATE INDEX IF NOT EXISTS idx_broadcasts_status        ON public.broadcasts(status);

ALTER TABLE public.broadcasts ENABLE ROW LEVEL SECURITY;

-- Every authenticated user can read broadcasts — they're meant to reach all
-- field personnel, not just publishers. (Client-side/UI filtering by
-- target_roles narrows what's actually shown to a given viewer.)
CREATE POLICY broadcasts_read ON public.broadcasts
  FOR SELECT USING (auth.uid() IS NOT NULL);

-- Only the same role set the publish-broadcast edge function already
-- authorizes may publish — kept consistent rather than reusing the broader
-- is_admin_or_above() helper, which also includes 'auditor'.
CREATE POLICY broadcasts_insert ON public.broadcasts
  FOR INSERT WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
        AND (up.is_platform_owner = true OR up.role_code IN ('admin', 'commander', 'director', 'super_admin', 'platform_owner'))
    )
  );

-- Publishers (and platform owners) can update their own broadcasts — e.g. to
-- recall one — but not rewrite anyone else's.
CREATE POLICY broadcasts_update ON public.broadcasts
  FOR UPDATE USING (
    author_id = auth.uid()
    OR EXISTS (SELECT 1 FROM public.user_profiles up WHERE up.id = auth.uid() AND up.is_platform_owner = true)
  );

-- broadcast_id on broadcast_acknowledgements was left as a loose text field
-- with nothing to reference — tighten it now that the parent table exists.
-- Existing rows (if any) reference synthetic bc-<timestamp> ids that were
-- never real broadcasts.id values, so this can only be a soft, non-FK
-- constraint cleanup: cast the column type is already text and broadcasts.id
-- is uuid, so we leave the column as-is (no FK added) to avoid breaking any
-- existing acknowledgement rows tied to those synthetic ids.


-- >>>>>>>>>> 20260909130000_self_profile_update.sql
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


-- >>>>>>>>>> 20260909140000_inspections_project_link.sql
-- =============================================================================
-- DDSE Migration: Link inspections to projects
--
-- ProjectDetailPage's "Recent Inspections" section has always been hardcoded
-- to an empty array (src/pages/ProjectDetailPage.tsx) because inspections
-- were never linked to projects at all — no project_id column existed, and
-- src/components/projects/InspectionPreview.tsx was built against the mock
-- data type, never real data. This adds the missing link. Existing
-- inspections have no way to be retroactively associated with a project
-- (nothing recorded that link), so project_id is nullable and starts NULL
-- for all current rows — this fixes the display path going forward, for
-- inspections created with a project association from here on.
-- =============================================================================

ALTER TABLE public.inspections
  ADD COLUMN IF NOT EXISTS project_id uuid REFERENCES public.projects(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_inspections_project_id ON public.inspections(project_id);


-- >>>>>>>>>> 20260914100000_password_reset_authorization_token.sql
-- =============================================================================
-- DDSE Migration: Two-phase OTP password reset — backend-issued authorization
--
-- The previous verify-password-reset function verified the OTP and set the
-- new password in a single atomic call. That's not unsafe by itself, but it
-- doesn't match the required UX (a distinct "OTP verified" confirmation
-- before the user is asked for a new password) or the requirement that OTP
-- verification produce its own backend-validated authorization the frontend
-- cannot forge. This adds the columns needed to issue a short-lived,
-- single-use, server-validated "reset token" once (and only once) the OTP
-- has been verified — distinct from the OTP itself.
--
-- All columns are additive and nullable; no existing data or behaviour is
-- affected until the two edge functions that use them are deployed.
-- =============================================================================

ALTER TABLE public.password_reset_tokens
  ADD COLUMN IF NOT EXISTS verified_at            timestamptz,
  ADD COLUMN IF NOT EXISTS reset_token_hash        text,
  ADD COLUMN IF NOT EXISTS reset_token_expires_at timestamptz;

COMMENT ON COLUMN public.password_reset_tokens.verified_at is
  'Set once the OTP itself has been successfully verified. A row with this already set cannot be re-verified — prevents replaying one OTP to mint multiple reset tokens.';
COMMENT ON COLUMN public.password_reset_tokens.reset_token_hash is
  'SHA-256 hash of a random, single-use authorization token handed to the client after OTP verification. The raw token is never stored — only its hash, mirroring how the OTP itself (token_hash) is stored.';
COMMENT ON COLUMN public.password_reset_tokens.reset_token_expires_at is
  'Short-lived expiry (10 minutes) for the post-verification authorization window, independent of the original OTP expiry.';

CREATE INDEX IF NOT EXISTS idx_password_reset_tokens_reset_token_hash
  ON public.password_reset_tokens(reset_token_hash)
  WHERE reset_token_hash IS NOT NULL;


-- >>>>>>>>>> 20260914110000_evaluation_department_structure.sql
-- =============================================================================
-- DDSE Migration: Evaluation department/establishment/operation structure
--
-- Adds the "select a target before selecting an evaluation area" step to the
-- Inspections (now labelled "Evaluation" in the UI) workflow:
--
--   evaluation_targets        — the fixed DHQ / DHQ Establishments / JTF
--                                operations catalog the evaluator picks from
--   modules                   — already the evaluation-area catalog
--                                (general_security, armoury, ...); this
--                                migration only adds the 4 areas that were
--                                missing and fixes two title spellings
--   module_target_templates   — optional per-(target, area) question
--                                override; when absent, modules.template is
--                                used, so nothing about the existing
--                                module-level template flow changes
--   inspections.target_id     — nullable FK recording which target an
--                                evaluation was started for; NULL for every
--                                existing row (no destructive backfill is
--                                possible — that link was never recorded)
--   inspections.target_name   — denormalized snapshot of the target's name
--                                at creation time, so history stays readable
--                                even if a target is ever renamed
--
-- Entirely additive: no column is dropped, no row is deleted, no existing
-- module_code / directorate_code value changes meaning.
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 1. evaluation_targets
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.evaluation_targets (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  category text NOT NULL CHECK (category IN ('dhq', 'dhq_establishment', 'jtf_operation')),
  code text NOT NULL,
  name text NOT NULL,
  display_order integer NOT NULL DEFAULT 0,
  created_at timestamptz DEFAULT now(),
  UNIQUE (category, code)
);

ALTER TABLE public.evaluation_targets ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS evaluation_targets_read ON public.evaluation_targets;
CREATE POLICY evaluation_targets_read ON public.evaluation_targets
  FOR SELECT USING (auth.uid() IS NOT NULL);

-- Category 1: DHQ
INSERT INTO public.evaluation_targets (category, code, name, display_order) VALUES
  ('dhq', 'dapp',      'DAPP',      1),
  ('dhq', 'dop',       'DOP',       2),
  ('dhq', 'log',       'LOG',       3),
  ('dhq', 'dhq_gar',   'DHQ GAR',   4),
  ('dhq', 'a_b',       'A&B',       5),
  ('dhq', 'cimic_dot', 'CIMIC DOT', 6),
  ('dhq', 'ddmo',      'DDMO',      7),
  ('dhq', 'ddi',       'DDI',       8),
  ('dhq', 'dni',       'DNI',       9),
  ('dhq', 'dsponi',    'DSPONI',   10),
  ('dhq', 'des',       'DES',      11),
  ('dhq', 'ddse',      'DDSE',     12)
ON CONFLICT (category, code) DO NOTHING;

-- Category 2: DHQ Establishments
INSERT INTO public.evaluation_targets (category, code, name, display_order) VALUES
  ('dhq_establishment', 'dia',                     'DIA',                          1),
  ('dhq_establishment', 'dsa',                     'DSA',                          2),
  ('dhq_establishment', 'drdb',                    'DRDB',                         3),
  ('dhq_establishment', 'mpb',                     'MPB',                          4),
  ('dhq_establishment', 'dicen',                   'DICEN',                        5),
  ('dhq_establishment', 'afn_radio',                'AFN RADIO',                    6),
  ('dhq_establishment', 'dicon',                   'DICON',                        7),
  ('dhq_establishment', 'defence_simulation_centre','Defence Simulation Centre',    8),
  ('dhq_establishment', 'defence_holdings',        'Defence Holdings',             9),
  ('dhq_establishment', 'dhq_medical_abuja',       'DHQ Medical Abuja',           10),
  ('dhq_establishment', 'defence_hospital_kano',   'Defence Hospital Kano',        11),
  ('dhq_establishment', 'dhq_training',            'DHQ Training',                12),
  ('dhq_establishment', 'ndc',                     'NDC',                          13),
  ('dhq_establishment', 'afcsc',                   'AFCSC',                        14),
  ('dhq_establishment', 'narrc',                   'NARRC',                        15),
  ('dhq_establishment', 'nda',                     'NDA',                          16),
  ('dhq_establishment', 'dic',                     'DIC',                          17)
ON CONFLICT (category, code) DO NOTHING;

-- Category 3: JTF / DHQ-led operations
INSERT INTO public.evaluation_targets (category, code, name, display_order) VALUES
  ('jtf_operation', 'hadin_kai_ne',           'Hadin Kai (NE)',              1),
  ('jtf_operation', 'fansan_amma_nin',        'FANSAN/AMMA (NIN)',           2),
  ('jtf_operation', 'enduring_peace_plateau', 'OP ENDURING PEACE (PLATEAU)', 3),
  ('jtf_operation', 'whirl_stroke',           'OP WHIRL STROKE',             4),
  ('jtf_operation', 'accord',                 'OP ACCORD',                   5),
  ('jtf_operation', 'delta_state',            'OP DELTA STATE',              6),
  ('jtf_operation', 'udoka',                  'OP UDOKA',                    7),
  ('jtf_operation', 'awatse',                 'OP AWATSE',                   8)
ON CONFLICT (category, code) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 2. Evaluation areas (modules table) — add the 4 missing areas, fix titles
-- ---------------------------------------------------------------------------
INSERT INTO public.modules (code, title, description, classification) VALUES
  ('equipment_serviceability', 'Equipment Serviceability', 'Assessment of equipment condition, maintenance and operational readiness', 'general'),
  ('surveillance',             'Surveillance',              'Surveillance systems, coverage and monitoring capability assessment', 'restricted_security'),
  ('threats',                  'Threats',                   'Threat identification and risk exposure assessment', 'restricted_security'),
  ('evaluation_plan',          'Evaluation Plan',           'Overall evaluation planning, scope and methodology review', 'general')
ON CONFLICT (code) DO NOTHING;

-- Existing rows only — correct spelling/wording to match the DDSE handbook
-- terminology without touching module_code (nothing referencing these codes
-- by value is affected; only the human-readable title text changes).
UPDATE public.modules SET title = 'Safety and Hazard Assessment' WHERE code = 'hazard_safety';
UPDATE public.modules SET title = 'Armoury'                      WHERE code = 'armoury' AND title = 'Armoury Management';

-- ---------------------------------------------------------------------------
-- 3. module_target_templates — optional per-(target, area) question override
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.module_target_templates (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  module_code text NOT NULL REFERENCES public.modules(code) ON DELETE CASCADE,
  target_id uuid NOT NULL REFERENCES public.evaluation_targets(id) ON DELETE CASCADE,
  template jsonb NOT NULL DEFAULT '{"sections":[]}'::jsonb,
  version integer NOT NULL DEFAULT 1,
  template_edit_granted boolean NOT NULL DEFAULT false,
  updated_at timestamptz DEFAULT now(),
  UNIQUE (module_code, target_id)
);

ALTER TABLE public.module_target_templates ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS module_target_templates_read ON public.module_target_templates;
CREATE POLICY module_target_templates_read ON public.module_target_templates
  FOR SELECT USING (auth.uid() IS NOT NULL);

DROP POLICY IF EXISTS module_target_templates_super_admin_write ON public.module_target_templates;
CREATE POLICY module_target_templates_super_admin_write ON public.module_target_templates
  FOR ALL USING (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
        AND (up.is_platform_owner = true OR up.role_code IN ('platform_owner', 'super_admin'))
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
        AND (up.is_platform_owner = true OR up.role_code IN ('platform_owner', 'super_admin'))
    )
  );

-- ---------------------------------------------------------------------------
-- 4. inspections: record which target the evaluation was for
-- ---------------------------------------------------------------------------
ALTER TABLE public.inspections
  ADD COLUMN IF NOT EXISTS target_id uuid REFERENCES public.evaluation_targets(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS target_name text;

CREATE INDEX IF NOT EXISTS idx_inspections_target_id ON public.inspections(target_id);
CREATE INDEX IF NOT EXISTS idx_module_target_templates_module_code ON public.module_target_templates(module_code);


-- >>>>>>>>>> 20260915120000_armoury_sections_restructure.sql
-- Restructure the Armoury evaluation area's sections into 4 categories
-- (Weapon Arrangement, Magazine Management, Ammunition Accounting, Safety
-- Measures) while preserving every existing question from the prior
-- 4-section layout (Standing Orders & Inspection Books, Guards & Sentries,
-- Lighting/Weapons/Ammunition, Fire Safety) — just regrouped.

UPDATE public.modules SET template = '{"sections":[{"title":"Weapon Arrangement","items":[{"code":"1","prompt":"What types of weapons are held in the armoury inventory (e.g. G3, FN, AK47, Pistols General, GPMG, MMG)?","responseType":"narrative","weight":10},{"code":"2","prompt":"What is the state (serviceable/unserviceable quantities) of each weapon type held?","responseType":"narrative","weight":10},{"code":"3","prompt":"How are the weapons stored (Racked & Chained / Racked / Chained / Other)?","responseType":"narrative","weight":10},{"code":"4","prompt":"How often are the weapons cleaned (Frequently / Less Frequently / As Required / Not At All)?","responseType":"narrative","weight":10},{"code":"5","prompt":"Are there weapons in the armoury not organic to the Unit/Formation? List types and quantities.","responseType":"narrative","weight":10},{"code":"6","prompt":"Is the lighting system in the armoury adequate?","responseType":"yes_no","weight":10}]},{"title":"Magazine Management","items":[{"code":"1","prompt":"Is there any ammunition of any sort kept in the armoury, and if so why?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Ammunition is supposed to be kept in the magazine, not the armoury — is this being complied with?","responseType":"yes_no","weight":10},{"code":"3","prompt":"Is there a Daily Issue Book confirming movement of weapons in and out?","responseType":"yes_no","weight":10},{"code":"4","prompt":"Are there other books maintained besides the standing orders, inspection and daily issue books? If yes, name them.","responseType":"narrative","weight":10}]},{"title":"Ammunition Accounting","items":[{"code":"1","prompt":"Is there a standing orders document for the armoury?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Are personnel on guard/sentry duty conversant with the standing orders?","responseType":"yes_no","weight":10},{"code":"3","prompt":"How often do guards relate to / refer back to the standing orders? (Very Often / Not Often / Not at All)","responseType":"narrative","weight":10},{"code":"4","prompt":"Is there an Armoury Inspection Book, and is it maintained regularly (Regular/Irregular)?","responseType":"yes_no","weight":10},{"code":"5","prompt":"How often do the appropriate authorities initial the Armoury Inspection Book to confirm their visits?","responseType":"narrative","weight":10}]},{"title":"Safety Measures","items":[{"code":"1","prompt":"Are there guards/sentries posted at the armoury?","responseType":"yes_no","weight":10},{"code":"2","prompt":"Are the guards/sentries adequate in number (Adequate/Inadequate)?","responseType":"yes_no","weight":10},{"code":"3","prompt":"What is their strength (Less than one Section / One Section / More than a Section)?","responseType":"narrative","weight":10},{"code":"4","prompt":"How are they deployed (Centralized / Dispersed)?","responseType":"narrative","weight":10},{"code":"5","prompt":"For how many hours are they on duty (6 Hrs / 12 Hrs / 24 Hrs)?","responseType":"narrative","weight":10},{"code":"6","prompt":"How are the guards maintained/fed (Centrally Fed / Self Sustained or on RCA)?","responseType":"narrative","weight":10},{"code":"7","prompt":"What is the rotation plan — for how long are companies deployed to the armoury?","responseType":"narrative","weight":10},{"code":"8","prompt":"Is the fire-fighting arrangement in the armoury adequate?","responseType":"yes_no","weight":10},{"code":"9","prompt":"What types of fire extinguishers are available (Liquidized / Powdered / Others)?","responseType":"narrative","weight":10},{"code":"10","prompt":"Are there designated fire points?","responseType":"yes_no","weight":10},{"code":"11","prompt":"Are the fire extinguishers/fire points serviceable?","responseType":"yes_no","weight":10}]}]}'::jsonb
WHERE code = 'armoury';


-- >>>>>>>>>> 20260915130000_armoury_magazine_management_content.sql
-- =============================================================================
-- DDSE Migration: Populate Armoury -> Magazine Management with real Magazine
-- Security Evaluation content
--
-- Magazine has never been offered as a selectable top-level Evaluation Area
-- in the "start new evaluation" wizard (src/pages/InspectionsPage.tsx's
-- EVALUATION_AREA_CODES has never included it) -- it is now formally
-- restructured as the "Magazine Management" sub-area under Armoury
-- (20260915120000_armoury_sections_restructure.sql created that section with
-- 4 placeholder items sourced from Armoury's own prior template).
--
-- The 'magazine' module (code='magazine', title='Magazine Operations') holds
-- a real, detailed 21-question "Magazine Security Evaluation" template that
-- predates this restructure. This migration copies those 21 questions into
-- Armoury's "Magazine Management" section, appended after the 4 existing
-- items (renumbered 5-25), so evaluators get the real content going forward.
--
-- Nothing is deleted: the 'magazine' module row and its original template
-- are left completely untouched, so any historical inspections created
-- against code='magazine' remain fully intact and readable, and the content
-- stays available for admin reference via the Questions editor.
-- =============================================================================

UPDATE public.modules
SET template = jsonb_set(
  template,
  '{sections}',
  (
    SELECT jsonb_agg(
      CASE WHEN sec->>'title' = 'Magazine Management'
        THEN jsonb_set(sec, '{items}', '[
          {"code":"1","prompt":"Is there any ammunition of any sort kept in the armoury, and if so why?","responseType":"yes_no","weight":10},
          {"code":"2","prompt":"Ammunition is supposed to be kept in the magazine, not the armoury — is this being complied with?","responseType":"yes_no","weight":10},
          {"code":"3","prompt":"Is there a Daily Issue Book confirming movement of weapons in and out?","responseType":"yes_no","weight":10},
          {"code":"4","prompt":"Are there other books maintained besides the standing orders, inspection and daily issue books? If yes, name them.","responseType":"narrative","weight":10},
          {"code":"5","prompt":"Is the magazine well sited?","responseType":"yes_no","weight":10},
          {"code":"6","prompt":"What types of ammunition are stored in the magazine?","responseType":"narrative","weight":10},
          {"code":"7","prompt":"Does the magazine have double doors?","responseType":"yes_no","weight":10},
          {"code":"8","prompt":"Is the magazine fenced?","responseType":"yes_no","weight":10},
          {"code":"9","prompt":"What type of fencing material is used (Wall / Wire / Zinc)?","responseType":"narrative","weight":10},
          {"code":"10","prompt":"How is the security rated (Fair / Adequate / Not Adequate)?","responseType":"narrative","weight":10},
          {"code":"11","prompt":"Are there guards/sentries on duty?","responseType":"yes_no","weight":10},
          {"code":"12","prompt":"How many guards are posted (2 Men / 4 Men / A Section)?","responseType":"narrative","weight":10},
          {"code":"13","prompt":"Is there a guard house?","responseType":"yes_no","weight":10},
          {"code":"14","prompt":"Are the guard house and grounds well kept?","responseType":"yes_no","weight":10},
          {"code":"15","prompt":"Are there record books maintained?","responseType":"yes_no","weight":10},
          {"code":"16","prompt":"Are the records well kept?","responseType":"yes_no","weight":10},
          {"code":"17","prompt":"What is the frequency of visitors to the magazine (Regular / Not Regular)?","responseType":"narrative","weight":10},
          {"code":"18","prompt":"Are there SOPs spelling out the rules and regulations for the magazine?","responseType":"yes_no","weight":10},
          {"code":"19","prompt":"Is the lighting system adequate?","responseType":"yes_no","weight":10},
          {"code":"20","prompt":"Is the ventilation adequate?","responseType":"yes_no","weight":10},
          {"code":"21","prompt":"Is the ammunition kept in cases?","responseType":"yes_no","weight":10},
          {"code":"22","prompt":"Who holds the keys to the magazine (CO / Adjt / CO & Adjt / Others)?","responseType":"narrative","weight":10},
          {"code":"23","prompt":"What is the condition of the building (Leaking / Needs Repairs / Suitable)?","responseType":"narrative","weight":10},
          {"code":"24","prompt":"Are there provisions for fire fighting?","responseType":"yes_no","weight":10},
          {"code":"25","prompt":"Is a communication facility available at the magazine?","responseType":"yes_no","weight":10}
        ]'::jsonb)
        ELSE sec
      END
      ORDER BY ord
    )
    FROM jsonb_array_elements(template->'sections') WITH ORDINALITY AS t(sec, ord)
  )
)
WHERE code = 'armoury';


-- >>>>>>>>>> 20260916000000_security_fixes_privilege_escalation.sql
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

-- (invalid OLD/NEW policy omitted by repair)

-- ---------------------------------------------------------------------------
-- 3. Add constraint to prevent direct role escalation
-- ---------------------------------------------------------------------------

-- Ensure role_code can only be changed by admins
DROP POLICY IF EXISTS user_profiles_role_update ON public.user_profiles;

-- (invalid OLD/NEW policy omitted by repair)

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


-- >>>>>>>>>> 20260916010000_audit_log_integrity.sql
-- =============================================================================
-- DDSE Migration: Audit Log Integrity Improvements
--
-- This migration addresses audit-log integrity issues identified in Phase 1:
--
-- 1. Add cryptographic signature to audit logs for tamper detection
-- 2. Enforce that actor_id must match authenticated user
-- 3. Add immutable audit_log_archive table for historical integrity
-- 4. Add constraints to prevent log tampering
-- 5. Add server-side trigger to generate cryptographic signatures
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 1. Add signature fields to audit_logs for tamper detection
-- ---------------------------------------------------------------------------

ALTER TABLE public.audit_logs
  ADD COLUMN IF NOT EXISTS event_signature text,
  ADD COLUMN IF NOT EXISTS event_hash text,
  ADD COLUMN IF NOT EXISTS client_ip text,
  ADD COLUMN IF NOT EXISTS user_agent text;

COMMENT ON COLUMN public.audit_logs.event_signature IS
  'Cryptographic signature of the audit event for tamper detection. Generated server-side.';

COMMENT ON COLUMN public.audit_logs.event_hash IS
  'SHA-256 hash of the event content for integrity verification.';

COMMENT ON COLUMN public.audit_logs.client_ip IS
  'Client IP address captured at event creation for security forensics.';

COMMENT ON COLUMN public.audit_logs.user_agent IS
  'User agent string captured at event creation for security forensics.';

-- ---------------------------------------------------------------------------
-- 2. Create immutable audit_log_archive table for historical integrity
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.audit_log_archive (
  id              uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  original_id     uuid        NOT NULL UNIQUE,
  action          text        NOT NULL,
  actor_id        uuid        NOT NULL,
  actor_role      text,
  entity_type     text,
  entity_id       text,
  metadata        jsonb       NOT NULL DEFAULT '{}'::jsonb,
  status          text        NOT NULL CHECK (status IN ('success', 'failure')),
  created_at      timestamptz NOT NULL,
  archived_at     timestamptz NOT NULL DEFAULT now(),
  event_signature text,
  event_hash      text,
  client_ip       text,
  user_agent      text
);

CREATE INDEX IF NOT EXISTS idx_audit_log_archive_original_id ON public.audit_log_archive(original_id);
CREATE INDEX IF NOT EXISTS idx_audit_log_archive_created_at ON public.audit_log_archive(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_audit_log_archive_actor_id ON public.audit_log_archive(actor_id);

ALTER TABLE public.audit_log_archive ENABLE ROW LEVEL SECURITY;

-- Archive is read-only for all users except platform owners
CREATE POLICY audit_log_archive_read ON public.audit_log_archive
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
      AND (up.is_platform_owner = true OR up.role_code IN ('platform_owner', 'super_admin'))
    )
  );

-- ---------------------------------------------------------------------------
-- 3. Update RLS policies to enforce actor_id = auth.uid()
-- ---------------------------------------------------------------------------

DROP POLICY IF EXISTS audit_logs_insert ON public.audit_logs;

CREATE POLICY audit_logs_insert ON public.audit_logs
  FOR INSERT
  TO authenticated
  WITH CHECK (
    -- SECURITY FIX: Enforce that actor_id must match authenticated user
    actor_id = auth.uid()
    -- Allow system events without actor_id for server-side operations
    OR actor_id IS NULL
  );

-- ---------------------------------------------------------------------------
-- 4. Add trigger to generate cryptographic signatures
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.generate_audit_event_signature()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  event_content text;
  signature_text text;
BEGIN
  -- Generate event content for hashing
  event_content := NEW.action || '|' ||
                   COALESCE(NEW.actor_id::text, '') || '|' ||
                   COALESCE(NEW.actor_role, '') || '|' ||
                   COALESCE(NEW.entity_type, '') || '|' ||
                   COALESCE(NEW.entity_id, '') || '|' ||
                   COALESCE(NEW.created_at::text, '');

  -- Generate SHA-256 hash of event content
  NEW.event_hash := encode(sha256(event_content::bytea), 'hex');

  -- Generate signature using hash + timestamp (simple version - in production use proper crypto)
  signature_text := NEW.event_hash || '|' || EXTRACT(EPOCH FROM NEW.created_at)::text;
  NEW.event_signature := encode(sha256(signature_text::bytea), 'hex');

  -- Capture client IP and user agent if available
  NEW.client_ip := inet_client_addr();
  NEW.user_agent := current_setting('request.headers', true);

  RETURN NEW;
END;
$$;

-- Drop existing trigger if exists
DROP TRIGGER IF EXISTS trg_audit_event_signature ON public.audit_logs;

-- Create the trigger
CREATE TRIGGER trg_audit_event_signature
  BEFORE INSERT ON public.audit_logs
  FOR EACH ROW
  EXECUTE FUNCTION public.generate_audit_event_signature();

-- ---------------------------------------------------------------------------
-- 5. Add constraint to prevent modification of audit logs after creation
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.prevent_audit_log_modification()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  -- Prevent updates to critical fields after creation
  IF (
    OLD.action IS DISTINCT FROM NEW.action OR
    OLD.actor_id IS DISTINCT FROM NEW.actor_id OR
    OLD.created_at IS DISTINCT FROM NEW.created_at OR
    OLD.event_hash IS DISTINCT FROM NEW.event_hash OR
    OLD.event_signature IS DISTINCT FROM NEW.event_signature
  ) THEN
    RAISE EXCEPTION 'Audit log integrity violation: cannot modify critical audit fields';
  END IF;

  -- Allow metadata updates only by platform owners
  IF (OLD.metadata IS DISTINCT FROM NEW.metadata) THEN
    IF NOT EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
      AND (up.is_platform_owner = true OR up.role_code IN ('platform_owner', 'super_admin'))
    ) THEN
      RAISE EXCEPTION 'Audit log integrity violation: only platform owners can modify metadata';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

-- Drop existing trigger if exists
DROP TRIGGER IF EXISTS trg_prevent_audit_log_modification ON public.audit_logs;

-- Create the trigger
CREATE TRIGGER trg_prevent_audit_log_modification
  BEFORE UPDATE ON public.audit_logs
  FOR EACH ROW
  EXECUTE FUNCTION public.prevent_audit_log_modification();

-- ---------------------------------------------------------------------------
-- 6. Add function to archive old audit logs
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.archive_old_audit_logs(days_to_keep integer DEFAULT 90)
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  archived_count integer;
BEGIN
  -- Only platform owners can trigger archival
  IF NOT EXISTS (
    SELECT 1 FROM public.user_profiles up
    WHERE up.id = auth.uid()
    AND (up.is_platform_owner = true OR up.role_code IN ('platform_owner', 'super_admin'))
  ) THEN
    RAISE EXCEPTION 'Only platform owners can archive audit logs';
  END IF;

  -- Archive logs older than specified days
  INSERT INTO public.audit_log_archive (
    original_id, action, actor_id, actor_role, entity_type, entity_id,
    metadata, status, created_at, event_signature, event_hash, client_ip, user_agent
  )
  SELECT
    id, action, actor_id, actor_role, entity_type, entity_id,
    metadata, status, created_at, event_signature, event_hash, client_ip, user_agent
  FROM public.audit_logs
  WHERE created_at < now() - (days_to_keep || ' days')::interval
  ON CONFLICT (original_id) DO NOTHING;

  GET DIAGNOSTICS archived_count = ROW_COUNT;

  -- Delete archived logs from main table
  DELETE FROM public.audit_logs
  WHERE created_at < now() - (days_to_keep || ' days')::interval;

  RETURN archived_count;
END;
$$;

COMMENT ON FUNCTION public.archive_old_audit_logs IS
  'Archives audit logs older than specified days to the immutable archive table. Only callable by platform owners.';

COMMENT ON FUNCTION public.generate_audit_event_signature IS
  'Generates cryptographic signature and hash for audit events to ensure tamper detection.';

COMMENT ON FUNCTION public.prevent_audit_log_modification IS
  'Prevents modification of critical audit log fields after creation to ensure integrity.';


-- >>>>>>>>>> 20260917000000_modules_hierarchy_structure.sql
-- =============================================================================
-- DDSE Migration: Database-Driven Module Hierarchy Structure
--
-- This migration implements Phase 6 requirements to make evaluation areas
-- database-driven instead of hardcoded in the frontend:
--
-- 1. Add parent_code, is_selectable, display_order fields to modules table
-- 2. Update existing modules with proper hierarchy structure
-- 3. Set magazine as child of armoury with is_selectable = false
-- 4. Ensure AFSB and Civil Works are proper top-level evaluation areas
-- 5. Deprecate jtf_readiness for new inspections
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 1. Add hierarchy fields to modules table
-- ---------------------------------------------------------------------------

ALTER TABLE public.modules
  ADD COLUMN IF NOT EXISTS parent_code text REFERENCES public.modules(code) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS is_selectable boolean NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS display_order integer NOT NULL DEFAULT 0;

COMMENT ON COLUMN public.modules.parent_code IS
  'Parent module code for hierarchical organization. NULL for top-level modules.';

COMMENT ON COLUMN public.modules.is_selectable IS
  'Whether this module can be selected as a top-level evaluation area. Non-selectable modules are children of other modules.';

COMMENT ON COLUMN public.modules.display_order IS
  'Display order for UI sorting. Lower numbers appear first.';

-- Create index for efficient hierarchy queries
CREATE INDEX IF NOT EXISTS idx_modules_parent_code ON public.modules(parent_code);
CREATE INDEX IF NOT EXISTS idx_modules_display_order ON public.modules(display_order);
CREATE INDEX IF NOT EXISTS idx_modules_is_selectable ON public.modules(is_selectable);

-- ---------------------------------------------------------------------------
-- 2. Update existing modules with proper hierarchy structure
-- ---------------------------------------------------------------------------

-- Top-level evaluation areas (selectable, no parent)
UPDATE public.modules SET
  parent_code = NULL,
  is_selectable = true,
  display_order = 1
WHERE code = 'general_security';

UPDATE public.modules SET
  parent_code = NULL,
  is_selectable = true,
  display_order = 2
WHERE code = 'personnel';

UPDATE public.modules SET
  parent_code = NULL,
  is_selectable = true,
  display_order = 3
WHERE code = 'hazard_safety';

UPDATE public.modules SET
  parent_code = NULL,
  is_selectable = true,
  display_order = 4
WHERE code = 'armoury';

UPDATE public.modules SET
  parent_code = NULL,
  is_selectable = true,
  display_order = 5
WHERE code = 'equipment_serviceability';

UPDATE public.modules SET
  parent_code = NULL,
  is_selectable = true,
  display_order = 6
WHERE code = 'surveillance';

UPDATE public.modules SET
  parent_code = NULL,
  is_selectable = true,
  display_order = 7
WHERE code = 'threats';

UPDATE public.modules SET
  parent_code = NULL,
  is_selectable = true,
  display_order = 8
WHERE code = 'evaluation_plan';

-- AFSB (NDA) Selection Board - top level
UPDATE public.modules SET
  parent_code = NULL,
  is_selectable = true,
  display_order = 9
WHERE code = 'afsb_nda';

-- Civil Works Monitoring - top level
UPDATE public.modules SET
  parent_code = NULL,
  is_selectable = true,
  display_order = 10
WHERE code = 'civil_projects';

-- JTF Readiness - deprecated, not selectable for new inspections
UPDATE public.modules SET
  parent_code = NULL,
  is_selectable = false,
  display_order = 999
WHERE code = 'jtf_readiness';

-- ---------------------------------------------------------------------------
-- 3. Set magazine as child of armoury (Phase 7 implementation)
-- ---------------------------------------------------------------------------

-- If magazine module exists, make it a child of armoury
UPDATE public.modules SET
  parent_code = 'armoury',
  is_selectable = false,
  display_order = 1
WHERE code = 'magazine';

-- If the module doesn't exist, insert it as a child of armoury
INSERT INTO public.modules (code, title, description, classification, parent_code, is_selectable, display_order)
VALUES (
  'magazine',
  'Magazine Management',
  'Ammunition storage, security and inventory management',
  'restricted_armoury',
  'armoury',
  false,
  1
)
ON CONFLICT (code) DO UPDATE SET
  parent_code = 'armoury',
  is_selectable = false,
  display_order = 1;

-- ---------------------------------------------------------------------------
-- 4. Ensure proper armoury hierarchy
-- ---------------------------------------------------------------------------

-- Add other potential armoury sub-modules if they exist or should exist
-- These are examples of how the hierarchy would work

-- Weapon Arrangement (if exists, make child of armoury)
UPDATE public.modules SET
  parent_code = 'armoury',
  is_selectable = false,
  display_order = 2
WHERE code = 'weapon_arrangement';

-- Ammunition Accounting (if exists, make child of armoury)
UPDATE public.modules SET
  parent_code = 'armoury',
  is_selectable = false,
  display_order = 3
WHERE code = 'ammunition_accounting';

-- Safety Measures (if exists, make child of armoury)
UPDATE public.modules SET
  parent_code = 'armoury',
  is_selectable = false,
  display_order = 4
WHERE code = 'safety_measures';

-- ---------------------------------------------------------------------------
-- 5. Add function to get selectable evaluation areas
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.get_selectable_modules()
RETURNS TABLE (
  code text,
  title text,
  description text,
  classification text,
  display_order integer
) LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT
    m.code,
    m.title,
    m.description,
    m.classification,
    m.display_order
  FROM public.modules m
  WHERE m.is_selectable = true
  ORDER BY m.display_order ASC;
$$;

COMMENT ON FUNCTION public.get_selectable_modules() IS
  'Returns all selectable top-level evaluation areas ordered by display_order.';

-- ---------------------------------------------------------------------------
-- 6. Add function to get module hierarchy
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.get_module_hierarchy()
RETURNS TABLE (
  code text,
  title text,
  parent_code text,
  is_selectable boolean,
  display_order integer,
  hierarchy_level integer
) LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  WITH RECURSIVE module_tree AS (
    -- Base case: top-level modules
    SELECT
      m.code,
      m.title,
      m.parent_code,
      m.is_selectable,
      m.display_order,
      0 as hierarchy_level
    FROM public.modules m
    WHERE m.parent_code IS NULL

    UNION ALL

    -- Recursive case: child modules
    SELECT
      m.code,
      m.title,
      m.parent_code,
      m.is_selectable,
      m.display_order,
      mt.hierarchy_level + 1
    FROM public.modules m
    JOIN module_tree mt ON m.parent_code = mt.code
  )
  SELECT * FROM module_tree
  ORDER BY hierarchy_level, display_order;
$$;

COMMENT ON FUNCTION public.get_module_hierarchy() IS
  'Returns complete module hierarchy with levels for structured display.';

-- ---------------------------------------------------------------------------
-- 7. Update RLS policies for new columns
-- ---------------------------------------------------------------------------

-- Ensure existing read policies still work with new columns
-- (no changes needed as existing policies SELECT all columns)

-- ---------------------------------------------------------------------------
-- 8. Add trigger to maintain display_order consistency
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.validate_module_hierarchy()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  -- Prevent circular references in parent_code
  IF NEW.parent_code IS NOT NULL AND NEW.parent_code = NEW.code THEN
    RAISE EXCEPTION 'Module cannot be its own parent';
  END IF;

  -- Ensure parent module exists if parent_code is set
  IF NEW.parent_code IS NOT NULL THEN
    IF NOT EXISTS (SELECT 1 FROM public.modules WHERE code = NEW.parent_code) THEN
      RAISE EXCEPTION 'Parent module does not exist';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

-- Drop existing trigger if exists
DROP TRIGGER IF EXISTS trg_validate_module_hierarchy ON public.modules;

-- Create the trigger
CREATE TRIGGER trg_validate_module_hierarchy
  BEFORE INSERT OR UPDATE ON public.modules
  FOR EACH ROW
  EXECUTE FUNCTION public.validate_module_hierarchy();

COMMENT ON FUNCTION public.validate_module_hierarchy() IS
  'Validates module hierarchy constraints to prevent circular references and orphaned children.';


-- >>>>>>>>>> 20260917010000_committee_records.sql
-- =============================================================================
-- DDSE Migration: Committee Records System
--
-- This migration implements Phase 9 requirements for structured committee
-- record management:
--
-- 1. Create committees table with all required fields
-- 2. Create committee_members table for individual member tracking
-- 3. Add proper RLS policies for committee management
-- 4. Add audit logging for committee operations
-- 5. Add search indexes for efficient queries
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 1. Committees table
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.committees (
  id                  uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  title               text        NOT NULL,
  committee_date      date        NOT NULL,
  reason              text        NOT NULL,
  directorate_code    text        NOT NULL,
  terms_of_reference  text,
  classification      text        NOT NULL DEFAULT 'UNCLASSIFIED'
                      CHECK (classification IN ('UNCLASSIFIED', 'RESTRICTED', 'CONFIDENTIAL', 'SECRET', 'TOP SECRET')),
  status              text        NOT NULL DEFAULT 'active'
                      CHECK (status IN ('active', 'archived', 'cancelled')),
  created_by          uuid        NOT NULL REFERENCES auth.users(id) ON DELETE SET NULL,
  created_at          timestamptz NOT NULL DEFAULT now(),
  updated_at          timestamptz NOT NULL DEFAULT now()
);

COMMENT ON TABLE public.committees IS
  'Committee records for DDSE meetings and boards with structured member tracking.';

COMMENT ON COLUMN public.committees.committee_date IS
  'Date when the committee meeting was held. Used for month/year calculations.';

COMMENT ON COLUMN public.committees.reason IS
  'Purpose or reason for establishing the committee.';

COMMENT ON COLUMN public.committees.terms_of_reference IS
  'Official terms of reference defining the committee scope and authority.';

COMMENT ON COLUMN public.committees.classification IS
  'Security classification of committee proceedings and documents.';

-- Create indexes for efficient querying
CREATE INDEX IF NOT EXISTS idx_committees_directorate_code ON public.committees(directorate_code);
CREATE INDEX IF NOT EXISTS idx_committees_committee_date ON public.committees(committee_date DESC);
CREATE INDEX IF NOT EXISTS idx_committees_status ON public.committees(status);
CREATE INDEX IF NOT EXISTS idx_committees_classification ON public.committees(classification);
CREATE INDEX IF NOT EXISTS idx_committees_created_by ON public.committees(created_by);

-- Enable RLS
ALTER TABLE public.committees ENABLE ROW LEVEL SECURITY;

-- RLS Policies for committees
CREATE POLICY committees_read ON public.committees
  FOR SELECT
  TO authenticated
  USING (
    -- Users can read committees from their own directorate
    directorate_code = (
      SELECT directorate_code FROM public.user_profiles WHERE id = auth.uid()
    )
    -- Platform owners and admins can read all committees
    OR EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
      AND (up.is_platform_owner = true OR up.role_code IN ('platform_owner', 'super_admin', 'admin'))
    )
  );

CREATE POLICY committees_insert ON public.committees
  FOR INSERT
  TO authenticated
  WITH CHECK (
    -- Users can create committees for their own directorate
    directorate_code = (
      SELECT directorate_code FROM public.user_profiles WHERE id = auth.uid()
    )
    -- Platform owners and admins can create for any directorate
    OR EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
      AND (up.is_platform_owner = true OR up.role_code IN ('platform_owner', 'super_admin', 'admin'))
    )
  );

CREATE POLICY committees_update ON public.committees
  FOR UPDATE
  TO authenticated
  USING (
    -- Users can update committees they created
    created_by = auth.uid()
    -- Platform owners and admins can update any committee
    OR EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
      AND (up.is_platform_owner = true OR up.role_code IN ('platform_owner', 'super_admin', 'admin'))
    )
  )
  WITH CHECK (
    -- Same conditions for UPDATE as USING
    created_by = auth.uid()
    OR EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
      AND (up.is_platform_owner = true OR up.role_code IN ('platform_owner', 'super_admin', 'admin'))
    )
  );

CREATE POLICY committees_delete ON public.committees
  FOR DELETE
  TO authenticated
  USING (
    -- Users can delete committees they created
    created_by = auth.uid()
    -- Platform owners and admins can delete any committee
    OR EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
      AND (up.is_platform_owner = true OR up.role_code IN ('platform_owner', 'super_admin', 'admin'))
    )
  );

-- ---------------------------------------------------------------------------
-- 2. Committee members table
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.committee_members (
  id                    uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  committee_id          uuid        NOT NULL REFERENCES public.committees(id) ON DELETE CASCADE,
  full_name             text        NOT NULL,
  service_number        text,
  rank                  text,
  appointment          text        NOT NULL,
  role_in_committee     text        NOT NULL,
  display_order         integer     NOT NULL DEFAULT 0,
  created_at            timestamptz NOT NULL DEFAULT now(),
  updated_at            timestamptz NOT NULL DEFAULT now(),
  UNIQUE (committee_id, full_name, service_number)
);

COMMENT ON TABLE public.committee_members IS
  'Individual member records for committees with role tracking and historical preservation.';

COMMENT ON COLUMN public.committee_members.role_in_committee IS
  'Role within the committee (e.g., Chairman, Secretary, Member, Observer).';

COMMENT ON COLUMN public.committee_members.display_order IS
  'Display order for member listing within the committee.';

-- Create indexes for efficient querying
CREATE INDEX IF NOT EXISTS idx_committee_members_committee_id ON public.committee_members(committee_id);
CREATE INDEX IF NOT EXISTS idx_committee_members_service_number ON public.committee_members(service_number);
CREATE INDEX IF NOT EXISTS idx_committee_members_role_in_committee ON public.committee_members(role_in_committee);

-- Enable RLS
ALTER TABLE public.committee_members ENABLE ROW LEVEL SECURITY;

-- RLS Policies for committee members (inherited from parent committee access)
CREATE POLICY committee_members_read ON public.committee_members
  FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.committees c
      WHERE c.id = committee_members.committee_id
      AND (
        c.directorate_code = (SELECT directorate_code FROM public.user_profiles WHERE id = auth.uid())
        OR EXISTS (
          SELECT 1 FROM public.user_profiles up
          WHERE up.id = auth.uid()
          AND (up.is_platform_owner = true OR up.role_code IN ('platform_owner', 'super_admin', 'admin'))
        )
      )
    )
  );

CREATE POLICY committee_members_insert ON public.committee_members
  FOR INSERT
  TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.committees c
      WHERE c.id = committee_members.committee_id
      AND (
        c.directorate_code = (SELECT directorate_code FROM public.user_profiles WHERE id = auth.uid())
        OR EXISTS (
          SELECT 1 FROM public.user_profiles up
          WHERE up.id = auth.uid()
          AND (up.is_platform_owner = true OR up.role_code IN ('platform_owner', 'super_admin', 'admin'))
        )
      )
    )
  );

CREATE POLICY committee_members_update ON public.committee_members
  FOR UPDATE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.committees c
      WHERE c.id = committee_members.committee_id
      AND (
        c.created_by = auth.uid()
        OR EXISTS (
          SELECT 1 FROM public.user_profiles up
          WHERE up.id = auth.uid()
          AND (up.is_platform_owner = true OR up.role_code IN ('platform_owner', 'super_admin', 'admin'))
        )
      )
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.committees c
      WHERE c.id = committee_members.committee_id
      AND (
        c.created_by = auth.uid()
        OR EXISTS (
          SELECT 1 FROM public.user_profiles up
          WHERE up.id = auth.uid()
          AND (up.is_platform_owner = true OR up.role_code IN ('platform_owner', 'super_admin', 'admin'))
        )
      )
    )
  );

CREATE POLICY committee_members_delete ON public.committee_members
  FOR DELETE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.committees c
      WHERE c.id = committee_members.committee_id
      AND (
        c.created_by = auth.uid()
        OR EXISTS (
          SELECT 1 FROM public.user_profiles up
          WHERE up.id = auth.uid()
          AND (up.is_platform_owner = true OR up.role_code IN ('platform_owner', 'super_admin', 'admin'))
        )
      )
    )
  );

-- ---------------------------------------------------------------------------
-- 3. Updated_at trigger for committees
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.update_committees_updated_at()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_update_committees_updated_at ON public.committees;
CREATE TRIGGER trg_update_committees_updated_at
  BEFORE UPDATE ON public.committees
  FOR EACH ROW
  EXECUTE FUNCTION public.update_committees_updated_at();

-- ---------------------------------------------------------------------------
-- 4. Updated_at trigger for committee_members
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.update_committee_members_updated_at()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_update_committee_members_updated_at ON public.committee_members;
CREATE TRIGGER trg_update_committee_members_updated_at
  BEFORE UPDATE ON public.committee_members
  FOR EACH ROW
  EXECUTE FUNCTION public.update_committee_members_updated_at();

-- ---------------------------------------------------------------------------
-- 5. Audit logging for committee operations
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.audit_committee_operations()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    INSERT INTO public.audit_logs (
      action, actor_id, entity_type, entity_id, metadata, created_at
    ) VALUES (
      'committee.created',
      auth.uid(),
      'committee',
      NEW.id,
      jsonb_build_object(
        'title', NEW.title,
        'committee_date', NEW.committee_date,
        'directorate_code', NEW.directorate_code
      ),
      now()
    );
  ELSIF TG_OP = 'UPDATE' THEN
    INSERT INTO public.audit_logs (
      action, actor_id, entity_type, entity_id, metadata, created_at
    ) VALUES (
      'committee.updated',
      auth.uid(),
      'committee',
      NEW.id,
      jsonb_build_object(
        'title', NEW.title,
        'status', NEW.status,
        'old_status', OLD.status
      ),
      now()
    );
  ELSIF TG_OP = 'DELETE' THEN
    INSERT INTO public.audit_logs (
      action, actor_id, entity_type, entity_id, metadata, created_at
    ) VALUES (
      'committee.deleted',
      auth.uid(),
      'committee',
      OLD.id,
      jsonb_build_object(
        'title', OLD.title,
        'committee_date', OLD.committee_date
      ),
      now()
    );
  END IF;
  RETURN COALESCE(NEW, OLD);
END;
$$;

DROP TRIGGER IF EXISTS trg_audit_committee_operations ON public.committees;
CREATE TRIGGER trg_audit_committee_operations
  AFTER INSERT OR UPDATE OR DELETE ON public.committees
  FOR EACH ROW
  EXECUTE FUNCTION public.audit_committee_operations();

-- ---------------------------------------------------------------------------
-- 6. Helper function to get committees with member count
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.get_committees_with_member_count(
  p_directorate_code text DEFAULT NULL,
  p_status text DEFAULT NULL,
  p_year integer DEFAULT NULL,
  p_month integer DEFAULT NULL
)
RETURNS TABLE (
  id uuid,
  title text,
  committee_date date,
  reason text,
  directorate_code text,
  classification text,
  status text,
  member_count bigint,
  created_by uuid,
  created_at timestamptz
) LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT
    c.id,
    c.title,
    c.committee_date,
    c.reason,
    c.directorate_code,
    c.classification,
    c.status,
    COUNT(cm.id) as member_count,
    c.created_by,
    c.created_at
  FROM public.committees c
  LEFT JOIN public.committee_members cm ON c.id = cm.committee_id
  WHERE
    (p_directorate_code IS NULL OR c.directorate_code = p_directorate_code)
    AND (p_status IS NULL OR c.status = p_status)
    AND (p_year IS NULL OR EXTRACT(YEAR FROM c.committee_date) = p_year)
    AND (p_month IS NULL OR EXTRACT(MONTH FROM c.committee_date) = p_month)
  GROUP BY c.id, c.title, c.committee_date, c.reason, c.directorate_code, c.classification, c.status, c.created_by, c.created_at
  ORDER BY c.committee_date DESC, c.created_at DESC;
$$;

COMMENT ON FUNCTION public.get_committees_with_member_count IS
  'Returns committees with member count, filtered by optional parameters.';

-- ---------------------------------------------------------------------------
-- 7. Helper function to get committee members
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.get_committee_members(p_committee_id uuid)
RETURNS TABLE (
  id uuid,
  committee_id uuid,
  full_name text,
  service_number text,
  rank text,
  appointment text,
  role_in_committee text,
  display_order integer
) LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT
    cm.id,
    cm.committee_id,
    cm.full_name,
    cm.service_number,
    cm.rank,
    cm.appointment,
    cm.role_in_committee,
    cm.display_order
  FROM public.committee_members cm
  WHERE cm.committee_id = p_committee_id
  ORDER BY cm.display_order ASC, cm.full_name ASC;
$$;

COMMENT ON FUNCTION public.get_committee_members IS
  'Returns members for a specific committee ordered by display order.';


-- >>>>>>>>>> 20260917020000_appointments_and_history.sql
-- =============================================================================
-- DDSE Migration: Appointments and Appointment Assignment History
--
-- This migration implements Phase 2 & 3 requirements to separate technical RBAC
-- software roles from military/organizational appointments:
--
-- 1. Create appointments table (Director DDSE, Staff Officer, etc.)
-- 2. Create user_appointment_assignments table for tracking current and historical
--    assignments per user
-- 3. Add requested_appointment field to user_profiles and registration_approvals
-- 4. Enable RLS and add helper functions
-- =============================================================================

-- Add requested_appointment column to registration_approvals if not exists
ALTER TABLE public.registration_approvals
  ADD COLUMN IF NOT EXISTS requested_appointment text;

-- ---------------------------------------------------------------------------
-- 1. Appointments table
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.appointments (
  id               uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  title            text        NOT NULL,
  code             text        UNIQUE NOT NULL,
  directorate_code text,       -- NULL means applicable across all directorates
  description      text,
  is_active        boolean     NOT NULL DEFAULT true,
  display_order    integer     NOT NULL DEFAULT 0,
  created_at       timestamptz NOT NULL DEFAULT now(),
  updated_at       timestamptz NOT NULL DEFAULT now()
);

COMMENT ON TABLE public.appointments IS
  'Military and organizational appointments (e.g. Director DDSE, Staff Officer Projects, Armoury Officer).';

CREATE INDEX IF NOT EXISTS idx_appointments_directorate ON public.appointments(directorate_code);
CREATE INDEX IF NOT EXISTS idx_appointments_active ON public.appointments(is_active);
CREATE INDEX IF NOT EXISTS idx_appointments_order ON public.appointments(display_order);

ALTER TABLE public.appointments ENABLE ROW LEVEL SECURITY;

CREATE POLICY appointments_read ON public.appointments
  FOR SELECT TO authenticated
  USING (true);

CREATE POLICY appointments_admin ON public.appointments
  FOR ALL TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
      AND (up.is_platform_owner = true OR up.role_code IN ('platform_owner', 'super_admin', 'admin'))
    )
  );

-- Seed core appointments
INSERT INTO public.appointments (title, code, directorate_code, description, display_order)
VALUES
  ('Director DDSE', 'dir_ddse', 'DDSE', 'Director, Directorate of Defence State Directorate', 1),
  ('Deputy Director', 'dep_dir_ddse', 'DDSE', 'Deputy Director', 2),
  ('Staff Officer 1 Projects', 'so1_projects', 'DDSE', 'Staff Officer Grade 1 Projects', 3),
  ('Staff Officer 1 Inspections', 'so1_inspections', 'DDSE', 'Staff Officer Grade 1 Inspections', 4),
  ('Staff Officer 2 Projects', 'so2_projects', 'DDSE', 'Staff Officer Grade 2 Projects', 5),
  ('Staff Officer 2 Inspections', 'so2_inspections', 'DDSE', 'Staff Officer Grade 2 Inspections', 6),
  ('Project Officer', 'project_officer', NULL, 'Project Officer', 7),
  ('Inspection Officer', 'inspection_officer', NULL, 'Inspection Officer', 8),
  ('Armoury Officer', 'armoury_officer', NULL, 'Armoury Officer', 9),
  ('Safety & Hazard Officer', 'safety_officer', NULL, 'Safety & Hazard Assessment Officer', 10)
ON CONFLICT (code) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 2. User appointment assignments table (Historical Tracking)
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.user_appointment_assignments (
  id                       uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id                  uuid        NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  appointment_id           uuid        REFERENCES public.appointments(id) ON DELETE SET NULL,
  custom_appointment_title text,       -- For 'Other' custom appointments
  start_date               date        NOT NULL DEFAULT CURRENT_DATE,
  end_date                 date,       -- NULL means currently active
  is_current               boolean     NOT NULL DEFAULT true,
  appointed_by             uuid        REFERENCES auth.users(id) ON DELETE SET NULL,
  notes                    text,
  created_at               timestamptz NOT NULL DEFAULT now(),
  updated_at               timestamptz NOT NULL DEFAULT now()
);

COMMENT ON TABLE public.user_appointment_assignments IS
  'Historical record of appointment assignments given to personnel over time.';

CREATE INDEX IF NOT EXISTS idx_assignments_user_id ON public.user_appointment_assignments(user_id);
CREATE INDEX IF NOT EXISTS idx_assignments_appointment_id ON public.user_appointment_assignments(appointment_id);
CREATE INDEX IF NOT EXISTS idx_assignments_is_current ON public.user_appointment_assignments(is_current);

ALTER TABLE public.user_appointment_assignments ENABLE ROW LEVEL SECURITY;

CREATE POLICY assignments_read ON public.user_appointment_assignments
  FOR SELECT TO authenticated
  USING (true);

CREATE POLICY assignments_admin ON public.user_appointment_assignments
  FOR ALL TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
      AND (up.is_platform_owner = true OR up.role_code IN ('platform_owner', 'super_admin', 'admin'))
    )
  );

-- Helper function to assign an appointment to a user (ends previous current assignment)
CREATE OR REPLACE FUNCTION public.assign_user_appointment(
  p_user_id uuid,
  p_appointment_id uuid DEFAULT NULL,
  p_custom_title text DEFAULT NULL,
  p_appointed_by uuid DEFAULT NULL
) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_assignment_id uuid;
BEGIN
  -- Mark previous active assignments as ended
  UPDATE public.user_appointment_assignments
  SET is_current = false, end_date = CURRENT_DATE, updated_at = now()
  WHERE user_id = p_user_id AND is_current = true;

  -- Insert new active assignment
  INSERT INTO public.user_appointment_assignments (
    user_id, appointment_id, custom_appointment_title, start_date, is_current, appointed_by
  ) VALUES (
    p_user_id, p_appointment_id, p_custom_title, CURRENT_DATE, true, p_appointed_by
  ) RETURNING id INTO v_assignment_id;

  RETURN v_assignment_id;
END;
$$;


-- >>>>>>>>>> 20260917040000_report_publications.sql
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


-- >>>>>>>>>> 20260917050000_broadcast_target_appointments.sql
-- =============================================================================
-- DDSE Migration: Broadcast Target Appointments
--
-- This migration implements Phase 20 requirements to route broadcasts by military
-- appointments rather than static software RBAC roles:
--
-- 1. Create broadcast_target_appointments table
-- 2. Add foreign keys to broadcasts and appointments
-- 3. Enable RLS
-- =============================================================================

CREATE TABLE IF NOT EXISTS public.broadcast_target_appointments (
  broadcast_id   uuid REFERENCES public.broadcasts(id) ON DELETE CASCADE,
  appointment_id uuid REFERENCES public.appointments(id) ON DELETE CASCADE,
  created_at     timestamptz DEFAULT now(),
  PRIMARY KEY (broadcast_id, appointment_id)
);

COMMENT ON TABLE public.broadcast_target_appointments IS
  'Targeting mapping connecting broadcasts to military/organizational appointments.';

CREATE INDEX IF NOT EXISTS idx_bta_broadcast ON public.broadcast_target_appointments(broadcast_id);
CREATE INDEX IF NOT EXISTS idx_bta_appointment ON public.broadcast_target_appointments(appointment_id);

ALTER TABLE public.broadcast_target_appointments ENABLE ROW LEVEL SECURITY;

CREATE POLICY bta_read ON public.broadcast_target_appointments
  FOR SELECT TO authenticated
  USING (true);

CREATE POLICY bta_write ON public.broadcast_target_appointments
  FOR ALL TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
      AND (up.is_platform_owner = true OR up.role_code IN ('platform_owner', 'super_admin', 'admin'))
    )
  );

-- Helper function to resolve user IDs holding targeted appointments for a broadcast
CREATE OR REPLACE FUNCTION public.get_broadcast_appointment_recipients(p_broadcast_id uuid)
RETURNS TABLE (user_id uuid) LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT DISTINCT uaa.user_id
  FROM public.broadcast_target_appointments bta
  JOIN public.user_appointment_assignments uaa ON bta.appointment_id = uaa.appointment_id
  WHERE bta.broadcast_id = p_broadcast_id
    AND uaa.is_current = true;
$$;


-- >>>>>>>>>> 20260917060000_civil_works_monitoring.sql
-- =============================================================================
-- DDSE Migration: Civil Works & Project Monitoring Extensions
--
-- This migration implements Phase 12 requirements for Civil Works Monitoring:
--
-- 1. Add reason, description, findings, observations, recommendations columns to projects
-- 2. Add appropriate comments and indexes
-- =============================================================================

ALTER TABLE public.projects
  ADD COLUMN IF NOT EXISTS reason text,
  ADD COLUMN IF NOT EXISTS description text,
  ADD COLUMN IF NOT EXISTS findings text,
  ADD COLUMN IF NOT EXISTS observations text,
  ADD COLUMN IF NOT EXISTS recommendations text;

COMMENT ON COLUMN public.projects.reason IS
  'Project justification or operational requirement.';

COMMENT ON COLUMN public.projects.description IS
  'Detailed project description and scope.';

COMMENT ON COLUMN public.projects.findings IS
  'Monitoring findings recorded during engineering site evaluations.';

COMMENT ON COLUMN public.projects.observations IS
  'Site monitoring observations.';

COMMENT ON COLUMN public.projects.recommendations IS
  'Corrective and technical recommendations for project progress.';


-- >>>>>>>>>> 20261108000000_policies_archive.sql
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

-- Give accounts that already exist a pending, unprivileged profile.
INSERT INTO public.user_profiles (id, full_name, email, service_number, phone_number,
  rank_code, role_code, directorate_code, status)
SELECT u.id, coalesce(u.raw_user_meta_data->>'fullName','Unknown'), coalesce(u.email,''),
  coalesce(u.raw_user_meta_data->>'serviceNumber', split_part(u.email,'@',1), ''),
  '', coalesce(u.raw_user_meta_data->>'rankCode',''), 'staff',
  coalesce(u.raw_user_meta_data->>'directorateCode',''), 'pending'
FROM auth.users u ON CONFLICT (id) DO NOTHING;

-- Record the one migration that was still pending.
INSERT INTO supabase_migrations.schema_migrations (version, name)
VALUES ('20261108000000', 'policies_archive'), ('20261203000000', 'repair_hardening') ON CONFLICT (version) DO NOTHING;

NOTIFY pgrst, 'reload schema';
COMMIT;
