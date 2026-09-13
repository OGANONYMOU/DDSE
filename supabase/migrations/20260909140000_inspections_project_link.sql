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
