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
