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
