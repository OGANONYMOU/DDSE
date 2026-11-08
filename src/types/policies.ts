export type PolicyClassification =
  | 'UNCLASSIFIED'
  | 'RESTRICTED'
  | 'CONFIDENTIAL'
  | 'SECRET'
  | 'TOP SECRET';

export type PolicyStatus = 'active' | 'under_review' | 'superseded' | 'archived';

export interface PolicyDocument {
  id: string;
  policyNumber: string;
  title: string;
  promulgationDate: string; // ISO Date YYYY-MM-DD
  approvingAuthority: string;
  lastReviewDate: string; // ISO Date YYYY-MM-DD
  classification: PolicyClassification;
  category: string;
  status: PolicyStatus;
  summary?: string;
  fileUrl?: string;
  fileName?: string;
  fileSize?: number;
  createdBy?: string;
  createdAt?: string;
  updatedAt?: string;
}

export interface PolicyFilters {
  searchQuery?: string;
  category?: string;
  classification?: PolicyClassification;
  status?: PolicyStatus;
  year?: number;
}

export interface PolicyFormData {
  policyNumber: string;
  title: string;
  promulgationDate: string;
  approvingAuthority: string;
  lastReviewDate: string;
  classification: PolicyClassification;
  category: string;
  status: PolicyStatus;
  summary?: string;
}

export const POLICY_CLASSIFICATIONS: PolicyClassification[] = [
  'UNCLASSIFIED',
  'RESTRICTED',
  'CONFIDENTIAL',
  'SECRET',
  'TOP SECRET',
];

export const POLICY_STATUSES: PolicyStatus[] = [
  'active',
  'under_review',
  'superseded',
  'archived',
];

export const POLICY_CATEGORIES = [
  'Standard & Evaluation',
  'Safety & Manual',
  'Armoury & Munitions',
  'Project Monitoring',
  'Civil & Infrastructure',
  'Operational Security',
] as const;
