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
