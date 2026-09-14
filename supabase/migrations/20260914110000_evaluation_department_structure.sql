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
