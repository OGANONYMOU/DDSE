-- =============================================================================
-- DDSE Migration: Populate Armoury -> Magazine Management with real Magazine
-- Security Evaluation content
--
-- Magazine has never been offered as a selectable top-level Evaluation Area
-- in the "start new evaluation" wizard (src/pages/InspectionsPage.tsx's
-- EVALUATION_AREA_CODES has never included it) -- it is now formally
-- restructured as the "Magazine Management" sub-area under Armoury
-- (20260915120000_armoury_sections_restructure.sql created that section with
-- 4 placeholder items sourced from Armoury's own prior template).
--
-- The 'magazine' module (code='magazine', title='Magazine Operations') holds
-- a real, detailed 21-question "Magazine Security Evaluation" template that
-- predates this restructure. This migration copies those 21 questions into
-- Armoury's "Magazine Management" section, appended after the 4 existing
-- items (renumbered 5-25), so evaluators get the real content going forward.
--
-- Nothing is deleted: the 'magazine' module row and its original template
-- are left completely untouched, so any historical inspections created
-- against code='magazine' remain fully intact and readable, and the content
-- stays available for admin reference via the Questions editor.
-- =============================================================================

UPDATE public.modules
SET template = jsonb_set(
  template,
  '{sections}',
  (
    SELECT jsonb_agg(
      CASE WHEN sec->>'title' = 'Magazine Management'
        THEN jsonb_set(sec, '{items}', '[
          {"code":"1","prompt":"Is there any ammunition of any sort kept in the armoury, and if so why?","responseType":"yes_no","weight":10},
          {"code":"2","prompt":"Ammunition is supposed to be kept in the magazine, not the armoury — is this being complied with?","responseType":"yes_no","weight":10},
          {"code":"3","prompt":"Is there a Daily Issue Book confirming movement of weapons in and out?","responseType":"yes_no","weight":10},
          {"code":"4","prompt":"Are there other books maintained besides the standing orders, inspection and daily issue books? If yes, name them.","responseType":"narrative","weight":10},
          {"code":"5","prompt":"Is the magazine well sited?","responseType":"yes_no","weight":10},
          {"code":"6","prompt":"What types of ammunition are stored in the magazine?","responseType":"narrative","weight":10},
          {"code":"7","prompt":"Does the magazine have double doors?","responseType":"yes_no","weight":10},
          {"code":"8","prompt":"Is the magazine fenced?","responseType":"yes_no","weight":10},
          {"code":"9","prompt":"What type of fencing material is used (Wall / Wire / Zinc)?","responseType":"narrative","weight":10},
          {"code":"10","prompt":"How is the security rated (Fair / Adequate / Not Adequate)?","responseType":"narrative","weight":10},
          {"code":"11","prompt":"Are there guards/sentries on duty?","responseType":"yes_no","weight":10},
          {"code":"12","prompt":"How many guards are posted (2 Men / 4 Men / A Section)?","responseType":"narrative","weight":10},
          {"code":"13","prompt":"Is there a guard house?","responseType":"yes_no","weight":10},
          {"code":"14","prompt":"Are the guard house and grounds well kept?","responseType":"yes_no","weight":10},
          {"code":"15","prompt":"Are there record books maintained?","responseType":"yes_no","weight":10},
          {"code":"16","prompt":"Are the records well kept?","responseType":"yes_no","weight":10},
          {"code":"17","prompt":"What is the frequency of visitors to the magazine (Regular / Not Regular)?","responseType":"narrative","weight":10},
          {"code":"18","prompt":"Are there SOPs spelling out the rules and regulations for the magazine?","responseType":"yes_no","weight":10},
          {"code":"19","prompt":"Is the lighting system adequate?","responseType":"yes_no","weight":10},
          {"code":"20","prompt":"Is the ventilation adequate?","responseType":"yes_no","weight":10},
          {"code":"21","prompt":"Is the ammunition kept in cases?","responseType":"yes_no","weight":10},
          {"code":"22","prompt":"Who holds the keys to the magazine (CO / Adjt / CO & Adjt / Others)?","responseType":"narrative","weight":10},
          {"code":"23","prompt":"What is the condition of the building (Leaking / Needs Repairs / Suitable)?","responseType":"narrative","weight":10},
          {"code":"24","prompt":"Are there provisions for fire fighting?","responseType":"yes_no","weight":10},
          {"code":"25","prompt":"Is a communication facility available at the magazine?","responseType":"yes_no","weight":10}
        ]'::jsonb)
        ELSE sec
      END
      ORDER BY ord
    )
    FROM jsonb_array_elements(template->'sections') WITH ORDINALITY AS t(sec, ord)
  )
)
WHERE code = 'armoury';
