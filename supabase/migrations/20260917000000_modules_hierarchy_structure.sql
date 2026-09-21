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
