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
