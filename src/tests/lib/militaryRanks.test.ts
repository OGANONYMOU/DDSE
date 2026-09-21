import { describe, it, expect } from 'vitest';
import {
  RANKS_BY_SERVICE,
  SERVICE_LABELS,
  SERVICE_ORDER,
  MILITARY_RANKS,
  resolveRankCode,
  getRankLabel,
  getServiceForRankCode,
  type MilitaryService,
  type RankOption,
} from '../../lib/militaryRanks';

describe('militaryRanks - Service Labels', () => {
  it('has correct service labels', () => {
    expect(SERVICE_LABELS.army).toBe('Nigerian Army');
    expect(SERVICE_LABELS.navy).toBe('Nigerian Navy');
    expect(SERVICE_LABELS.airforce).toBe('Nigerian Air Force');
  });

  it('has correct service order', () => {
    expect(SERVICE_ORDER).toEqual(['army', 'navy', 'airforce']);
  });
});

describe('militaryRanks - Rank Ordering', () => {
  it('orders army ranks from highest to lowest', () => {
    const armyRanks = RANKS_BY_SERVICE.army;
    expect(armyRanks).toHaveLength(17);
    expect(armyRanks[0].code).toBe('army_gen');
    expect(armyRanks[0].label).toBe('General');
    expect(armyRanks[armyRanks.length - 1].code).toBe('army_pte');
    expect(armyRanks[armyRanks.length - 1].label).toBe('Private');
  });

  it('orders navy ranks from highest to lowest', () => {
    const navyRanks = RANKS_BY_SERVICE.navy;
    expect(navyRanks).toHaveLength(16);
    expect(navyRanks[0].code).toBe('navy_adm');
    expect(navyRanks[0].label).toBe('Admiral');
    expect(navyRanks[navyRanks.length - 1].code).toBe('navy_os');
    expect(navyRanks[navyRanks.length - 1].label).toBe('Ordinary Seaman');
  });

  it('orders air force ranks from highest to lowest', () => {
    const airForceRanks = RANKS_BY_SERVICE.airforce;
    expect(airForceRanks).toHaveLength(17);
    expect(airForceRanks[0].code).toBe('af_acm');
    expect(airForceRanks[0].label).toBe('Air Chief Marshal');
    expect(airForceRanks[airForceRanks.length - 1].code).toBe('af_ac');
    expect(airForceRanks[airForceRanks.length - 1].label).toBe('Aircraftman');
  });

  it('has correct order property for each rank', () => {
    const armyRanks = RANKS_BY_SERVICE.army;
    armyRanks.forEach((rank, index) => {
      expect(rank.order).toBe(index + 1);
    });
  });
});

describe('militaryRanks - Rank Codes and Namespacing', () => {
  it('namespaces army rank codes correctly', () => {
    const armyRanks = RANKS_BY_SERVICE.army;
    armyRanks.forEach((rank) => {
      expect(rank.code).toMatch(/^army_/);
      expect(rank.service).toBe('army');
    });
  });

  it('namespaces navy rank codes correctly', () => {
    const navyRanks = RANKS_BY_SERVICE.navy;
    navyRanks.forEach((rank) => {
      expect(rank.code).toMatch(/^navy_/);
      expect(rank.service).toBe('navy');
    });
  });

  it('namespaces air force rank codes correctly', () => {
    const airForceRanks = RANKS_BY_SERVICE.airforce;
    airForceRanks.forEach((rank) => {
      expect(rank.code).toMatch(/^af_/);
      expect(rank.service).toBe('airforce');
    });
  });

  it('has unique rank codes across all services', () => {
    const allCodes = MILITARY_RANKS.map((r) => r.code);
    const uniqueCodes = new Set(allCodes);
    expect(uniqueCodes.size).toBe(allCodes.length);
  });
});

describe('militaryRanks - Service Filtering', () => {
  it('filters ranks by service correctly', () => {
    const armyRanks = RANKS_BY_SERVICE.army;
    const navyRanks = RANKS_BY_SERVICE.navy;
    const airForceRanks = RANKS_BY_SERVICE.airforce;

    expect(armyRanks.every((r) => r.service === 'army')).toBe(true);
    expect(navyRanks.every((r) => r.service === 'navy')).toBe(true);
    expect(airForceRanks.every((r) => r.service === 'airforce')).toBe(true);
  });

  it('does not mix ranks between services', () => {
    const armyRanks = RANKS_BY_SERVICE.army;
    const navyRanks = RANKS_BY_SERVICE.navy;
    const airForceRanks = RANKS_BY_SERVICE.airforce;

    const armyCodes = new Set(armyRanks.map((r) => r.code));
    const navyCodes = new Set(navyRanks.map((r) => r.code));
    const airForceCodes = new Set(airForceRanks.map((r) => r.code));

    expect([...armyCodes].some((code) => navyCodes.has(code))).toBe(false);
    expect([...armyCodes].some((code) => airForceCodes.has(code))).toBe(false);
    expect([...navyCodes].some((code) => airForceCodes.has(code))).toBe(false);
  });
});

describe('militaryRanks - Rank Resolution', () => {
  it('resolves valid rank codes correctly', () => {
    const armyGen = resolveRankCode('army_gen');
    expect(armyGen).not.toBeNull();
    expect(armyGen?.label).toBe('General');
    expect(armyGen?.service).toBe('army');

    const navyAdm = resolveRankCode('navy_adm');
    expect(navyAdm).not.toBeNull();
    expect(navyAdm?.label).toBe('Admiral');
    expect(navyAdm?.service).toBe('navy');

    const afAcm = resolveRankCode('af_acm');
    expect(afAcm).not.toBeNull();
    expect(afAcm?.label).toBe('Air Chief Marshal');
    expect(afAcm?.service).toBe('airforce');
  });

  it('returns null for invalid rank codes', () => {
    expect(resolveRankCode('invalid_code')).toBeNull();
    expect(resolveRankCode('')).toBeNull();
    expect(resolveRankCode(null)).toBeNull();
    expect(resolveRankCode(undefined)).toBeNull();
  });

  it('resolves legacy rank codes to current equivalents', () => {
    // Legacy un-namespaced codes should resolve to army equivalents
    const legacyGen = resolveRankCode('gen');
    expect(legacyGen).not.toBeNull();
    expect(legacyGen?.code).toBe('army_gen');
    expect(legacyGen?.service).toBe('army');

    const legacyPte = resolveRankCode('pte');
    expect(legacyPte).not.toBeNull();
    expect(legacyPte?.code).toBe('army_pte');
    expect(legacyPte?.service).toBe('army');
  });
});

describe('militaryRanks - Rank Labels', () => {
  it('returns correct label for valid rank codes', () => {
    expect(getRankLabel('army_gen')).toBe('General');
    expect(getRankLabel('navy_adm')).toBe('Admiral');
    expect(getRankLabel('af_acm')).toBe('Air Chief Marshal');
  });

  it('returns "Not on file" for null/undefined codes', () => {
    expect(getRankLabel(null)).toBe('Not on file');
    expect(getRankLabel(undefined)).toBe('Not on file');
    expect(getRankLabel('')).toBe('Not on file');
  });

  it('returns raw code for unknown rank codes', () => {
    expect(getRankLabel('unknown_code')).toBe('unknown_code');
  });
});

describe('militaryRanks - Service Detection', () => {
  it('detects service from rank codes correctly', () => {
    expect(getServiceForRankCode('army_gen')).toBe('army');
    expect(getServiceForRankCode('navy_adm')).toBe('navy');
    expect(getServiceForRankCode('af_acm')).toBe('airforce');
  });

  it('returns null for invalid rank codes', () => {
    expect(getServiceForRankCode('invalid_code')).toBeNull();
    expect(getServiceForRankCode('')).toBeNull();
    expect(getServiceForRankCode(null)).toBeNull();
    expect(getServiceForRankCode(undefined)).toBeNull();
  });

  it('detects service from legacy codes', () => {
    expect(getServiceForRankCode('gen')).toBe('army');
    expect(getServiceForRankCode('pte')).toBe('army');
  });
});

describe('militaryRanks - Rank Properties', () => {
  it('has required properties for each rank', () => {
    MILITARY_RANKS.forEach((rank) => {
      expect(rank).toHaveProperty('code');
      expect(rank).toHaveProperty('label');
      expect(rank).toHaveProperty('abbreviation');
      expect(rank).toHaveProperty('service');
      expect(rank).toHaveProperty('order');

      expect(typeof rank.code).toBe('string');
      expect(typeof rank.label).toBe('string');
      expect(typeof rank.abbreviation).toBe('string');
      expect(typeof rank.service).toBe('string');
      expect(typeof rank.order).toBe('number');
    });
  });

  it('has non-empty abbreviations', () => {
    MILITARY_RANKS.forEach((rank) => {
      expect(rank.abbreviation.length).toBeGreaterThan(0);
    });
  });

  it('has valid order values (positive integers)', () => {
    MILITARY_RANKS.forEach((rank) => {
      expect(rank.order).toBeGreaterThan(0);
      expect(Number.isInteger(rank.order)).toBe(true);
    });
  });
});

describe('militaryRanks - Complete Rank Sets', () => {
  it('has expected number of army ranks', () => {
    expect(RANKS_BY_SERVICE.army.length).toBe(17);
  });

  it('has expected number of navy ranks', () => {
    expect(RANKS_BY_SERVICE.navy.length).toBe(16);
  });

  it('has expected number of air force ranks', () => {
    expect(RANKS_BY_SERVICE.airforce.length).toBe(17);
  });

  it('has correct total number of ranks', () => {
    expect(MILITARY_RANKS.length).toBe(50); // 17 + 16 + 17
  });
});

describe('militaryRanks - Service-Specific Rank Examples', () => {
  it('has correct army rank examples', () => {
    const armyGen = RANKS_BY_SERVICE.army.find((r) => r.code === 'army_gen');
    expect(armyGen?.label).toBe('General');
    expect(armyGen?.abbreviation).toBe('Gen');

    const armyLt = RANKS_BY_SERVICE.army.find((r) => r.code === 'army_lt');
    expect(armyLt?.label).toBe('Lieutenant');
    expect(armyLt?.abbreviation).toBe('Lt');
  });

  it('has correct navy rank examples', () => {
    const navyCapt = RANKS_BY_SERVICE.navy.find((r) => r.code === 'navy_capt');
    expect(navyCapt?.label).toBe('Captain');
    expect(navyCapt?.abbreviation).toBe('Capt');

    const navyLt = RANKS_BY_SERVICE.navy.find((r) => r.code === 'navy_lt');
    expect(navyLt?.label).toBe('Lieutenant');
    expect(navyLt?.abbreviation).toBe('Lt');
  });

  it('has correct air force rank examples', () => {
    const afGpCapt = RANKS_BY_SERVICE.airforce.find((r) => r.code === 'af_gpcapt');
    expect(afGpCapt?.label).toBe('Group Captain');
    expect(afGpCapt?.abbreviation).toBe('Gp Capt');

    const afFltLt = RANKS_BY_SERVICE.airforce.find((r) => r.code === 'af_fltlt');
    expect(afFltLt?.label).toBe('Flight Lieutenant');
    expect(afFltLt?.abbreviation).toBe('Flt Lt');
  });
});
