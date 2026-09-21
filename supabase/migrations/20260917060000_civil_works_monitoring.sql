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
