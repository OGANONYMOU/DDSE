export interface Committee {
  id: string;
  title: string;
  committeeDate: string; // ISO date string
  reason: string;
  directorateCode: string;
  termsOfReference?: string;
  classification: 'UNCLASSIFIED' | 'RESTRICTED' | 'CONFIDENTIAL' | 'SECRET' | 'TOP SECRET';
  status: 'active' | 'archived' | 'cancelled';
  createdBy: string;
  createdAt: string;
  updatedAt: string;
  memberCount?: number;
}

export interface CommitteeMember {
  id: string;
  committeeId: string;
  fullName: string;
  serviceNumber?: string;
  rank?: string;
  appointment: string;
  roleInCommittee: string;
  displayOrder: number;
  createdAt: string;
  updatedAt: string;
}

export interface CommitteeWithMembers extends Committee {
  members: CommitteeMember[];
}

export interface CommitteeFilters {
  directorateCode?: string;
  status?: string;
  year?: number;
  month?: number;
  searchQuery?: string;
}

export interface CommitteeFormData {
  title: string;
  committeeDate: string;
  reason: string;
  directorateCode: string;
  termsOfReference?: string;
  classification: 'UNCLASSIFIED' | 'RESTRICTED' | 'CONFIDENTIAL' | 'SECRET' | 'TOP SECRET';
  status?: 'active' | 'archived' | 'cancelled';
}

export interface CommitteeMemberFormData {
  fullName: string;
  serviceNumber?: string;
  rank?: string;
  appointment: string;
  roleInCommittee: string;
  displayOrder?: number;
}

export const COMMITTEE_ROLES = [
  'Chairman',
  'Secretary',
  'Member',
  'Observer',
] as const;

export const COMMITTEE_CLASSIFICATIONS = [
  'UNCLASSIFIED',
  'RESTRICTED',
  'CONFIDENTIAL',
  'SECRET',
  'TOP SECRET',
] as const;

export const COMMITTEE_STATUSES = [
  'active',
  'archived',
  'cancelled',
] as const;
