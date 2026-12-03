// Dev-only sample data for Dev Access Panel sign-ins, which have no Supabase session.

import { supabase } from '../lib/supabase';
import { MOCK_PROJECTS, MOCK_PROJECT_DETAILS, type MockProject } from '../lib/mock-data';
import type { Project, ProjectDetail, ProjectFilter, DocType } from '../types/projects';
import type { InspectionRow } from './inspections';

export async function shouldUseMockProjects(): Promise<boolean> {
  if (!import.meta.env.DEV) return false;
  const { data } = await supabase.auth.getSession();
  return !data.session;
}

const stamp = (date: string) => `${date}T00:00:00Z`;

function toProject(p: MockProject): Project {
  return {
    id: p.id, projectCode: p.projectCode, title: p.title, type: p.type,
    status: p.status, priority: p.priority, riskLevel: p.riskLevel,
    location: p.location, directorateCode: p.directorateCode,
    contractor: p.contractor, leadInspectorId: null, leadInspectorName: p.leadInspector,
    budgetNgn: p.budgetNGN, completionPercent: p.completionPercent,
    startDate: p.startDate, endDate: p.endDate, classification: 'INTERNAL',
    finalScore: null, reason: null, summary: null, notes: null,
    createdBy: 'mock', updatedBy: null,
    createdAt: stamp(p.startDate), updatedAt: stamp(p.startDate),
  };
}

export function listMockProjects(filter: ProjectFilter): Project[] {
  const q = filter.search?.toLowerCase();
  const matches = (value: string, wanted?: string) => !wanted || wanted === 'all' || value === wanted;
  return MOCK_PROJECTS.map(toProject).filter((p) =>
    matches(p.status, filter.status) &&
    matches(p.priority, filter.priority) &&
    matches(p.riskLevel, filter.riskLevel) &&
    matches(p.directorateCode, filter.directorateCode) &&
    (!q || [p.title, p.projectCode, p.contractor, p.location].some((v) => v?.toLowerCase().includes(q))),
  );
}

export function getMockProjectDetail(id: string): ProjectDetail | null {
  const found = MOCK_PROJECTS.find((p) => p.id === id);
  if (!found) return null;
  const project = toProject(found);
  const detail = MOCK_PROJECT_DETAILS[id];
  const base = { projectId: id, createdAt: project.createdAt, updatedAt: project.updatedAt };

  return {
    project,
    budgetItems: [],
    milestones: (detail?.milestones ?? []).map((m, i) => ({
      ...base, id: `${id}-${m.id}`, title: m.title, targetDate: m.targetDate,
      completedDate: m.completedDate ?? null, status: m.status,
      displayOrder: i, notes: null, createdBy: 'mock',
    })),
    documents: (detail?.documents ?? []).map((d) => ({
      id: d.id, projectId: id, title: d.title, docType: d.type as DocType,
      fileName: d.title, filePath: '', contentType: null, sizeBytes: null,
      sha256Hash: null, classification: 'INTERNAL', revision: 1, supersedesId: null,
      uploadedBy: d.uploadedBy, uploadedByName: d.uploadedBy, createdAt: stamp(d.uploadedAt),
    })),
    riskFlags: (detail?.safetyIssues ?? []).map((s) => ({
      ...base, id: s.id, title: s.title, severity: s.severity, status: s.status,
      description: null, reportedBy: 'mock', reportedAt: stamp(s.reportedAt),
      resolvedBy: null, resolvedAt: null,
    })),
    reviews: (detail?.recommendations ?? []).map((r) => ({
      ...base, id: r.id, title: r.title, body: r.body, priority: r.priority, status: r.status,
      issuedBy: r.issuedBy, issuedAt: stamp(r.issuedAt), resolvedBy: null, resolvedAt: null,
    })),
  };
}

export function listMockProjectInspections(id: string): InspectionRow[] {
  const directorateCode = MOCK_PROJECTS.find((p) => p.id === id)?.directorateCode ?? '';
  return (MOCK_PROJECT_DETAILS[id]?.inspections ?? []).map((i) => ({
    id: i.id, moduleCode: '', title: i.title, directorateCode, status: i.status,
    scoreOverall: i.score, createdBy: i.inspector, createdAt: stamp(i.date), updatedAt: stamp(i.date),
  }));
}
