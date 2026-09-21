import { describe, it, expect } from 'vitest';

interface Report {
  id: string;
  status: string;
  classification: string;
}

function validateReportPublicationPolicy(report: Report): { canPublish: boolean; reason?: string } {
  const normStatus = (report.status || '').toLowerCase();
  const normClassification = (report.classification || '').toUpperCase();

  if (normStatus !== 'approved') {
    return { canPublish: false, reason: 'Only Approved reports may be published.' };
  }

  if (normClassification !== 'UNCLASSIFIED') {
    return { canPublish: false, reason: 'Only UNCLASSIFIED reports may be published to the DHQ Website.' };
  }

  return { canPublish: true };
}

describe('Report Publication Security Policy', () => {
  it('allows publication of Approved UNCLASSIFIED reports', () => {
    const report: Report = { id: 'rep-1', status: 'approved', classification: 'UNCLASSIFIED' };
    const res = validateReportPublicationPolicy(report);
    expect(res.canPublish).toBe(true);
  });

  it('denies publication of Draft UNCLASSIFIED reports', () => {
    const report: Report = { id: 'rep-2', status: 'draft', classification: 'UNCLASSIFIED' };
    const res = validateReportPublicationPolicy(report);
    expect(res.canPublish).toBe(false);
    expect(res.reason).toContain('Approved reports');
  });

  it('denies publication of Approved CONFIDENTIAL reports', () => {
    const report: Report = { id: 'rep-3', status: 'approved', classification: 'CONFIDENTIAL' };
    const res = validateReportPublicationPolicy(report);
    expect(res.canPublish).toBe(false);
    expect(res.reason).toContain('UNCLASSIFIED reports');
  });

  it('denies publication of Approved TOP SECRET reports', () => {
    const report: Report = { id: 'rep-4', status: 'approved', classification: 'TOP SECRET' };
    const res = validateReportPublicationPolicy(report);
    expect(res.canPublish).toBe(false);
    expect(res.reason).toContain('UNCLASSIFIED reports');
  });
});
