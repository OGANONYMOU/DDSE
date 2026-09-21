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
