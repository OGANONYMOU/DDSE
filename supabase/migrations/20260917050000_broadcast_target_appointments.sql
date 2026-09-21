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
