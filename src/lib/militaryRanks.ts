// Nigerian Armed Forces rank structures — Army, Navy, Air Force.
// Single source of truth for rank selection across registration (AuthPage)
// and admin personnel management (PersonnelDossier). Previously three
// separate, inconsistent, Army-only-and-partly-incorrect hardcoded lists
// existed (AuthPage.tsx, lib/api.ts, lib/mockAuth.ts) with no concept of
// service branch at all.
//
// Ranks are ordered highest to lowest within each service. Codes are
// namespaced by service (army_*, navy_*, af_*) so a rank_code alone is
// self-describing — no separate "service" column is needed in the database.

export type MilitaryService = 'army' | 'navy' | 'airforce';

export interface RankOption {
  code:         string;
  label:        string;
  abbreviation: string;
  service:      MilitaryService;
  order:        number; // 1 = highest within its service
}

export const SERVICE_LABELS: Record<MilitaryService, string> = {
  army:     'Nigerian Army',
  navy:     'Nigerian Navy',
  airforce: 'Nigerian Air Force',
};

export const SERVICE_ORDER: MilitaryService[] = ['army', 'navy', 'airforce'];

function build(service: MilitaryService, entries: Array<[code: string, label: string, abbreviation: string]>): RankOption[] {
  return entries.map(([code, label, abbreviation], i) => ({
    code: `${service === 'airforce' ? 'af' : service}_${code}`,
    label,
    abbreviation,
    service,
    order: i + 1,
  }));
}

const ARMY_RANKS: RankOption[] = build('army', [
  ['gen',    'General',              'Gen'],
  ['ltgen',  'Lieutenant General',   'Lt Gen'],
  ['mgen',   'Major General',        'Maj Gen'],
  ['biggen', 'Brigadier General',    'Brig Gen'],
  ['col',    'Colonel',              'Col'],
  ['ltcol',  'Lieutenant Colonel',   'Lt Col'],
  ['maj',    'Major',                'Maj'],
  ['capt',   'Captain',              'Capt'],
  ['lt',     'Lieutenant',           'Lt'],
  ['2lt',    'Second Lieutenant',    '2Lt'],
  ['mwo',    'Master Warrant Officer','MWO'],
  ['wo',     'Warrant Officer',      'WO'],
  ['ssgt',   'Staff Sergeant',       'S/Sgt'],
  ['sgt',    'Sergeant',             'Sgt'],
  ['cpl',    'Corporal',             'Cpl'],
  ['lcpl',   'Lance Corporal',       'L/Cpl'],
  ['pte',    'Private',              'Pte'],
]);

const NAVY_RANKS: RankOption[] = build('navy', [
  ['adm',    'Admiral',              'Adm'],
  ['vadm',   'Vice Admiral',         'Vice Adm'],
  ['radm',   'Rear Admiral',         'Rear Adm'],
  ['cdre',   'Commodore',            'Cdre'],
  ['capt',   'Captain',              'Capt'],
  ['cdr',    'Commander',            'Cdr'],
  ['ltcdr',  'Lieutenant Commander', 'Lt Cdr'],
  ['lt',     'Lieutenant',           'Lt'],
  ['sublt',  'Sub Lieutenant',       'Sub Lt'],
  ['mid',    'Midshipman',           'Mid'],
  ['wo',     'Warrant Officer',      'WO'],
  ['cpo',    'Chief Petty Officer',  'CPO'],
  ['po',     'Petty Officer',        'PO'],
  ['ls',     'Leading Seaman',       'LS'],
  ['ab',     'Able Seaman',          'AB'],
  ['os',     'Ordinary Seaman',      'OS'],
]);

const AIR_FORCE_RANKS: RankOption[] = build('airforce', [
  ['acm',     'Air Chief Marshal',   'ACM'],
  ['am',      'Air Marshal',         'AM'],
  ['avm',     'Air Vice Marshal',    'AVM'],
  ['afcdre',  'Air Commodore',       'Air Cdre'],
  ['gpcapt',  'Group Captain',       'Gp Capt'],
  ['wgcdr',   'Wing Commander',      'Wg Cdr'],
  ['sqnldr',  'Squadron Leader',     'Sqn Ldr'],
  ['fltlt',   'Flight Lieutenant',   'Flt Lt'],
  ['fgoffr',  'Flying Officer',      'Fg Offr'],
  ['pltoffr', 'Pilot Officer',       'Plt Offr'],
  ['mwo',     'Master Warrant Officer','MWO'],
  ['wo',      'Warrant Officer',     'WO'],
  ['fsgt',    'Flight Sergeant',     'F/Sgt'],
  ['sgt',     'Sergeant',            'Sgt'],
  ['cpl',     'Corporal',            'Cpl'],
  ['lcpl',    'Lance Corporal',      'L/Cpl'],
  ['ac',      'Aircraftman',         'AC'],
]);

export const RANKS_BY_SERVICE: Record<MilitaryService, RankOption[]> = {
  army: ARMY_RANKS,
  navy: NAVY_RANKS,
  airforce: AIR_FORCE_RANKS,
};

export const MILITARY_RANKS: RankOption[] = [...ARMY_RANKS, ...NAVY_RANKS, ...AIR_FORCE_RANKS];

const RANKS_BY_CODE: Record<string, RankOption> = Object.fromEntries(
  MILITARY_RANKS.map((r) => [r.code, r])
);

// Every rank code that existed before this module — all three legacy lists
// were Army-only, so every legacy code maps to its correct Army equivalent.
// This lets existing user_profiles.rank_code values (already stored, no
// migration performed) keep resolving to a real label instead of showing
// as raw/unknown, without needing any database change.
const LEGACY_RANK_MAP: Record<string, string> = {
  pte: 'army_pte', lcpl: 'army_lcpl', cpl: 'army_cpl', sgt: 'army_sgt', ssgt: 'army_ssgt',
  wo: 'army_wo', wo1: 'army_wo', wo2: 'army_wo', mwo: 'army_wo', awo: 'army_wo',
  '2lt': 'army_2lt', lt: 'army_lt', capt: 'army_capt', maj: 'army_maj',
  ltcol: 'army_ltcol', col: 'army_col', brig: 'army_biggen',
  mgen: 'army_mgen', ltgen: 'army_ltgen', gen: 'army_gen',
};

export function resolveRankCode(code: string | null | undefined): RankOption | null {
  if (!code) return null;
  return RANKS_BY_CODE[code] ?? RANKS_BY_CODE[LEGACY_RANK_MAP[code] ?? ''] ?? null;
}

export function getRankLabel(code: string | null | undefined): string {
  if (!code) return 'Not on file';
  return resolveRankCode(code)?.label ?? code;
}

export function getServiceForRankCode(code: string | null | undefined): MilitaryService | null {
  return resolveRankCode(code)?.service ?? null;
}
