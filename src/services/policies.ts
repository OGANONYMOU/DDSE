import { supabase, supabaseMisconfigured } from '../lib/supabase';
import type {
  PolicyDocument,
  PolicyFilters,
  PolicyFormData,
} from '../types/policies';

const MOCK_STORAGE_KEY = 'ddse_policies_archive_mock';

export const INITIAL_MOCK_POLICIES: PolicyDocument[] = [
  {
    id: 'pol-001',
    policyNumber: 'DDSE/POL/2021/04',
    title: 'Standing Directive on Explosive Ordnance Storage & Magazine Safety',
    promulgationDate: '2021-04-14',
    approvingAuthority: 'Chief of Defence Staff (CDS)',
    lastReviewDate: '2024-06-10',
    classification: 'SECRET',
    category: 'Armoury & Munitions',
    status: 'active',
    summary: 'Comprehensive mandatory regulations governing explosive limit weights, separation distances, lightning protection systems, and temperature surveillance in all armed forces depots.',
    fileName: 'DDSE-POL-2021-04-Ammunition-Safety.pdf',
    fileSize: 4280120,
    fileUrl: '/documents/policies/DDSE-POL-2021-04.pdf',
    createdAt: '2021-04-14T09:00:00Z',
  },
  {
    id: 'pol-002',
    policyNumber: 'DDSE/POL/2022/01',
    title: 'Joint Services Infrastructure Evaluation & BoQ Verification Standard',
    promulgationDate: '2022-01-20',
    approvingAuthority: 'Director DDSE',
    lastReviewDate: '2024-08-15',
    classification: 'CONFIDENTIAL',
    category: 'Civil & Infrastructure',
    status: 'active',
    summary: 'Operational benchmark for military civil engineering works, structural tolerance checks, structural defect scoring, and bill of quantities (BoQ) sign-off.',
    fileName: 'DDSE-POL-2022-01-Infra-BoQ-Standard.pdf',
    fileSize: 3140500,
    fileUrl: '/documents/policies/DDSE-POL-2022-01.pdf',
    createdAt: '2022-01-20T10:30:00Z',
  },
  {
    id: 'pol-003',
    policyNumber: 'DDSE/POL/2020/09',
    title: 'Armed Forces Hazard Classification & Emergency Mitigation Protocol',
    promulgationDate: '2020-09-05',
    approvingAuthority: 'Defence Headquarters Council',
    lastReviewDate: '2024-03-22',
    classification: 'RESTRICTED',
    category: 'Safety & Manual',
    status: 'active',
    summary: 'Codified hazard risk index (HRI) levels, emergency evacuation routes, chemical incident containment protocols, and commanding officer responsibilities.',
    fileName: 'DDSE-POL-2020-09-Hazard-Protocols.pdf',
    fileSize: 2854000,
    fileUrl: '/documents/policies/DDSE-POL-2020-09.pdf',
    createdAt: '2020-09-05T08:15:00Z',
  },
  {
    id: 'pol-004',
    policyNumber: 'DDSE/POL/2019/11',
    title: 'Military Facility Environmental & Structural Integrity Doctrine',
    promulgationDate: '2019-11-12',
    approvingAuthority: 'Permanent Secretary / Ministry of Defence',
    lastReviewDate: '2023-11-30',
    classification: 'RESTRICTED',
    category: 'Standard & Evaluation',
    status: 'active',
    summary: 'Standard operating procedures for periodic facility inspections, water run-off, retaining wall surveillance, and base readiness metrics.',
    fileName: 'DDSE-POL-2019-11-Facility-Doctrine.pdf',
    fileSize: 5120300,
    fileUrl: '/documents/policies/DDSE-POL-2019-11.pdf',
    createdAt: '2019-11-12T11:45:00Z',
  },
  {
    id: 'pol-005',
    policyNumber: 'DDSE/POL/2023/02',
    title: 'Directorate Incident Reporting, Escalation & Inquiry Procedures',
    promulgationDate: '2023-02-18',
    approvingAuthority: 'Director General Safety & Standardisation',
    lastReviewDate: '2024-07-01',
    classification: 'CONFIDENTIAL',
    category: 'Operational Security',
    status: 'under_review',
    summary: 'Formal escalation timelines, Board of Inquiry (BOI) composition guidelines, and digital evidence custody standards for all safety and security incidents.',
    fileName: 'DDSE-POL-2023-02-Incident-Reporting.pdf',
    fileSize: 1940000,
    fileUrl: '/documents/policies/DDSE-POL-2023-02.pdf',
    createdAt: '2023-02-18T14:20:00Z',
  },
  {
    id: 'pol-006',
    policyNumber: 'DDSE/POL/2022/08',
    title: 'Tactical Operations Armoury Access & Biometric Verification Protocol',
    promulgationDate: '2022-08-30',
    approvingAuthority: 'Chief of Army Staff (COAS)',
    lastReviewDate: '2024-05-19',
    classification: 'TOP SECRET',
    category: 'Armoury & Munitions',
    status: 'active',
    summary: 'High-clearance security directives enforcing two-man rule, electronic ledger synchronisation, and biometric verification prior to magazine entry.',
    fileName: 'DDSE-POL-2022-08-Biometric-Access.pdf',
    fileSize: 6710400,
    fileUrl: '/documents/policies/DDSE-POL-2022-08.pdf',
    createdAt: '2022-08-30T16:00:00Z',
  },
];

// Helper to access mock storage
function getStoredMockPolicies(): PolicyDocument[] {
  try {
    const raw = localStorage.getItem(MOCK_STORAGE_KEY);
    if (!raw) {
      localStorage.setItem(MOCK_STORAGE_KEY, JSON.stringify(INITIAL_MOCK_POLICIES));
      return INITIAL_MOCK_POLICIES;
    }
    return JSON.parse(raw) as PolicyDocument[];
  } catch {
    return INITIAL_MOCK_POLICIES;
  }
}

function saveStoredMockPolicies(policies: PolicyDocument[]) {
  try {
    localStorage.setItem(MOCK_STORAGE_KEY, JSON.stringify(policies));
  } catch {
    // Ignore storage quota errors
  }
}

/**
 * Fetch list of policies with optional search and filters.
 * Attempts Supabase query first; falls back smoothly to local mock data.
 */
export async function getPolicies(filters?: PolicyFilters): Promise<PolicyDocument[]> {
  if (!supabaseMisconfigured) {
    try {
      let query = supabase
        .from('policies')
        .select('*')
        .order('promulgation_date', { ascending: false });

      if (filters?.category) {
        query = query.eq('category', filters.category);
      }
      if (filters?.classification) {
        query = query.eq('classification', filters.classification);
      }
      if (filters?.status) {
        query = query.eq('status', filters.status);
      }
      if (filters?.searchQuery?.trim()) {
        const q = filters.searchQuery.trim();
        query = query.or(`title.ilike.%${q}%,approving_authority.ilike.%${q}%,policy_number.ilike.%${q}%`);
      }

      const { data, error } = await query;
      if (!error && data && data.length > 0) {
        return data.map((r) => ({
          id: r.id,
          policyNumber: r.policy_number,
          title: r.title,
          promulgationDate: r.promulgation_date,
          approvingAuthority: r.approving_authority,
          lastReviewDate: r.last_review_date,
          classification: r.classification,
          category: r.category,
          status: r.status,
          summary: r.summary,
          fileUrl: r.file_url,
          fileName: r.file_name,
          fileSize: r.file_size,
          createdBy: r.created_by,
          createdAt: r.created_at,
          updatedAt: r.updated_at,
        }));
      }
    } catch {
      // Supabase table may not be migrated yet; fallback to mock data
    }
  }

  // Fallback to mock state
  let list = getStoredMockPolicies();

  if (filters?.category) {
    list = list.filter((p) => p.category === filters.category);
  }
  if (filters?.classification) {
    list = list.filter((p) => p.classification === filters.classification);
  }
  if (filters?.status) {
    list = list.filter((p) => p.status === filters.status);
  }
  if (filters?.searchQuery?.trim()) {
    const q = filters.searchQuery.trim().toLowerCase();
    list = list.filter(
      (p) =>
        p.title.toLowerCase().includes(q) ||
        p.approvingAuthority.toLowerCase().includes(q) ||
        p.policyNumber.toLowerCase().includes(q)
    );
  }

  return list;
}

/**
 * Upload a policy document to the Supabase Storage bucket 'policy-documents'
 */
export async function uploadPolicyFile(file: File): Promise<{ fileUrl: string; fileName: string; fileSize: number }> {
  if (!supabaseMisconfigured) {
    try {
      const sanitizedName = file.name.replace(/[^a-zA-Z0-9._-]/g, '_');
      const filePath = `${Date.now()}_${sanitizedName}`;

      const { error: uploadError } = await supabase.storage
        .from('policy-documents')
        .upload(filePath, file, { cacheControl: '3600', upsert: false });

      if (!uploadError) {
        const { data: publicUrlData } = supabase.storage
          .from('policy-documents')
          .getPublicUrl(filePath);

        return {
          fileUrl: publicUrlData?.publicUrl || `/storage/policy-documents/${filePath}`,
          fileName: file.name,
          fileSize: file.size,
        };
      }
    } catch {
      // fallback to mock upload
    }
  }

  // Mock upload response
  return {
    fileUrl: URL.createObjectURL(file),
    fileName: file.name,
    fileSize: file.size,
  };
}

/**
 * Create a new policy
 */
export async function createPolicy(
  data: PolicyFormData,
  fileMeta?: { fileUrl?: string; fileName?: string; fileSize?: number }
): Promise<PolicyDocument> {
  if (!supabaseMisconfigured) {
    try {
      const { data: inserted, error } = await supabase
        .from('policies')
        .insert({
          policy_number: data.policyNumber,
          title: data.title,
          promulgation_date: data.promulgationDate,
          approving_authority: data.approvingAuthority,
          last_review_date: data.lastReviewDate,
          classification: data.classification,
          category: data.category,
          status: data.status,
          summary: data.summary,
          file_url: fileMeta?.fileUrl,
          file_name: fileMeta?.fileName,
          file_size: fileMeta?.fileSize,
        })
        .select()
        .single();

      if (!error && inserted) {
        return {
          id: inserted.id,
          policyNumber: inserted.policy_number,
          title: inserted.title,
          promulgationDate: inserted.promulgation_date,
          approvingAuthority: inserted.approving_authority,
          lastReviewDate: inserted.last_review_date,
          classification: inserted.classification,
          category: inserted.category,
          status: inserted.status,
          summary: inserted.summary,
          fileUrl: inserted.file_url,
          fileName: inserted.file_name,
          fileSize: inserted.file_size,
          createdAt: inserted.created_at,
          updatedAt: inserted.updated_at,
        };
      }
    } catch {
      // Fallback to local mock state
    }
  }

  const newPolicy: PolicyDocument = {
    id: `pol-${Date.now()}`,
    policyNumber: data.policyNumber,
    title: data.title,
    promulgationDate: data.promulgationDate,
    approvingAuthority: data.approvingAuthority,
    lastReviewDate: data.lastReviewDate,
    classification: data.classification,
    category: data.category,
    status: data.status,
    summary: data.summary,
    fileUrl: fileMeta?.fileUrl,
    fileName: fileMeta?.fileName,
    fileSize: fileMeta?.fileSize,
    createdAt: new Date().toISOString(),
  };

  const stored = getStoredMockPolicies();
  stored.unshift(newPolicy);
  saveStoredMockPolicies(stored);
  return newPolicy;
}

/**
 * Delete a policy by ID
 */
export async function deletePolicy(id: string): Promise<void> {
  if (!supabaseMisconfigured) {
    try {
      const { error } = await supabase.from('policies').delete().eq('id', id);
      if (!error) return;
    } catch {
      // Fallback to mock state
    }
  }

  const stored = getStoredMockPolicies().filter((p) => p.id !== id);
  saveStoredMockPolicies(stored);
}

/**
 * Delete multiple policies
 */
export async function deletePolicies(ids: string[]): Promise<void> {
  if (!supabaseMisconfigured) {
    try {
      const { error } = await supabase.from('policies').delete().in('id', ids);
      if (!error) return;
    } catch {
      // Fallback
    }
  }

  const stored = getStoredMockPolicies().filter((p) => !ids.includes(p.id));
  saveStoredMockPolicies(stored);
}
