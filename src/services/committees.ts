import { supabase } from '../lib/supabase';
import type {
  Committee,
  CommitteeWithMembers,
  CommitteeMember,
  CommitteeFilters,
  CommitteeFormData,
  CommitteeMemberFormData,
} from '../types/committees';
import {
  COMMITTEE_ROLES,
  COMMITTEE_CLASSIFICATIONS,
  COMMITTEE_STATUSES,
} from '../types/committees';

export type {
  Committee,
  CommitteeWithMembers,
  CommitteeMember,
  CommitteeFilters,
  CommitteeFormData,
  CommitteeMemberFormData,
};

export {
  COMMITTEE_ROLES,
  COMMITTEE_CLASSIFICATIONS,
  COMMITTEE_STATUSES,
};

// ============================================================================
// COMMITTEE CRUD OPERATIONS
// ============================================================================

export async function getCommittees(filters?: CommitteeFilters): Promise<Committee[]> {
  let query = supabase
    .from('committees')
    .select(`
      id,
      title,
      committee_date,
      reason,
      directorate_code,
      terms_of_reference,
      classification,
      status,
      created_by,
      created_at,
      updated_at
    `);

  if (filters?.directorateCode) {
    query = query.eq('directorate_code', filters.directorateCode);
  }
  if (filters?.status) {
    query = query.eq('status', filters.status);
  }
  if (filters?.year) {
    query = query.gte('committee_date', `${filters.year}-01-01`)
           .lt('committee_date', `${filters.year + 1}-01-01`);
  }
  if (filters?.month) {
    query = query.gte('committee_date', `${filters.year || new Date().getFullYear()}-${String(filters.month).padStart(2, '0')}-01`)
           .lt('committee_date', `${filters.year || new Date().getFullYear()}-${String(filters.month + 1).padStart(2, '0')}-01`);
  }
  if (filters?.searchQuery) {
    query = query.ilike('title', `%${filters.searchQuery}%`);
  }

  const { data, error } = await query
    .order('committee_date', { ascending: false })
    .order('created_at', { ascending: false });

  if (error) throw error;

  const committees = (data || []).map((c) => ({
    id: c.id,
    title: c.title,
    committeeDate: c.committee_date,
    reason: c.reason,
    directorateCode: c.directorate_code,
    termsOfReference: c.terms_of_reference,
    classification: c.classification,
    status: c.status,
    createdBy: c.created_by,
    createdAt: c.created_at,
    updatedAt: c.updated_at,
  })) as Committee[];

  // Get member counts for each committee
  const committeeIds = committees.map((c) => c.id);
  if (committeeIds.length === 0) return committees;

  const { data: memberCounts } = await supabase
    .from('committee_members')
    .select('committee_id')
    .in('committee_id', committeeIds);

  const counts: Record<string, number> = {};
  (memberCounts || []).forEach((m) => {
    counts[m.committee_id] = (counts[m.committee_id] || 0) + 1;
  });

  return committees.map((c) => ({
    ...c,
    memberCount: counts[c.id] || 0,
  }));
}

export async function getCommittee(committeeId: string): Promise<CommitteeWithMembers> {
  const { data: committee, error: committeeError } = await supabase
    .from('committees')
    .select(`
      id,
      title,
      committee_date,
      reason,
      directorate_code,
      terms_of_reference,
      classification,
      status,
      created_by,
      created_at,
      updated_at
    `)
    .eq('id', committeeId)
    .single();

  if (committeeError) throw committeeError;

  const { data: members, error: membersError } = await supabase
    .from('committee_members')
    .select('*')
    .eq('committee_id', committeeId)
    .order('display_order', { ascending: true })
    .order('full_name', { ascending: true });

  if (membersError) throw membersError;

  return {
    id: committee.id,
    title: committee.title,
    committeeDate: committee.committee_date,
    reason: committee.reason,
    directorateCode: committee.directorate_code,
    termsOfReference: committee.terms_of_reference,
    classification: committee.classification,
    status: committee.status,
    createdBy: committee.created_by,
    createdAt: committee.created_at,
    updatedAt: committee.updated_at,
    members: (members || []).map((m) => ({
      id: m.id,
      committeeId: m.committee_id,
      fullName: m.full_name,
      serviceNumber: m.service_number,
      rank: m.rank,
      appointment: m.appointment,
      roleInCommittee: m.role_in_committee,
      displayOrder: m.display_order,
      createdAt: m.created_at,
      updatedAt: m.updated_at,
    })) as CommitteeMember[],
  };
}

export async function createCommittee(
  formData: CommitteeFormData,
  members: CommitteeMemberFormData[]
): Promise<Committee> {
  const { data: committee, error: committeeError } = await supabase
    .from('committees')
    .insert({
      title: formData.title,
      committee_date: formData.committeeDate,
      reason: formData.reason,
      directorate_code: formData.directorateCode,
      terms_of_reference: formData.termsOfReference,
      classification: formData.classification,
      status: formData.status || 'active',
    })
    .select()
    .single();

  if (committeeError) throw committeeError;

  // Add members if provided
  if (members.length > 0) {
    const memberData = members.map((m, index) => ({
      committee_id: committee.id,
      full_name: m.fullName,
      service_number: m.serviceNumber,
      rank: m.rank,
      appointment: m.appointment,
      role_in_committee: m.roleInCommittee,
      display_order: m.displayOrder ?? index,
    }));

    const { error: membersError } = await supabase
      .from('committee_members')
      .insert(memberData);

    if (membersError) throw membersError;
  }

  return {
    id: committee.id,
    title: committee.title,
    committeeDate: committee.committee_date,
    reason: committee.reason,
    directorateCode: committee.directorate_code,
    termsOfReference: committee.terms_of_reference,
    classification: committee.classification,
    status: committee.status,
    createdBy: committee.created_by,
    createdAt: committee.created_at,
    updatedAt: committee.updated_at,
    memberCount: members.length,
  };
}

export async function updateCommittee(
  committeeId: string,
  formData: CommitteeFormData
): Promise<Committee> {
  const { data, error } = await supabase
    .from('committees')
    .update({
      title: formData.title,
      committee_date: formData.committeeDate,
      reason: formData.reason,
      directorate_code: formData.directorateCode,
      terms_of_reference: formData.termsOfReference,
      classification: formData.classification,
      status: formData.status,
    })
    .eq('id', committeeId)
    .select()
    .single();

  if (error) throw error;

  return {
    id: data.id,
    title: data.title,
    committeeDate: data.committee_date,
    reason: data.reason,
    directorateCode: data.directorate_code,
    termsOfReference: data.terms_of_reference,
    classification: data.classification,
    status: data.status,
    createdBy: data.created_by,
    createdAt: data.created_at,
    updatedAt: data.updated_at,
  };
}

export async function deleteCommittee(committeeId: string): Promise<void> {
  const { error } = await supabase
    .from('committees')
    .delete()
    .eq('id', committeeId);

  if (error) throw error;
}

// ============================================================================
// COMMITTEE MEMBER OPERATIONS
// ============================================================================

export async function addCommitteeMember(
  committeeId: string,
  memberData: CommitteeMemberFormData
): Promise<CommitteeMember> {
  const { data, error } = await supabase
    .from('committee_members')
    .insert({
      committee_id: committeeId,
      full_name: memberData.fullName,
      service_number: memberData.serviceNumber,
      rank: memberData.rank,
      appointment: memberData.appointment,
      role_in_committee: memberData.roleInCommittee,
      display_order: memberData.displayOrder || 0,
    })
    .select()
    .single();

  if (error) throw error;

  return {
    id: data.id,
    committeeId: data.committee_id,
    fullName: data.full_name,
    serviceNumber: data.service_number,
    rank: data.rank,
    appointment: data.appointment,
    roleInCommittee: data.role_in_committee,
    displayOrder: data.display_order,
    createdAt: data.created_at,
    updatedAt: data.updated_at,
  };
}

export async function updateCommitteeMember(
  memberId: string,
  memberData: CommitteeMemberFormData
): Promise<CommitteeMember> {
  const { data, error } = await supabase
    .from('committee_members')
    .update({
      full_name: memberData.fullName,
      service_number: memberData.serviceNumber,
      rank: memberData.rank,
      appointment: memberData.appointment,
      role_in_committee: memberData.roleInCommittee,
      display_order: memberData.displayOrder,
    })
    .eq('id', memberId)
    .select()
    .single();

  if (error) throw error;

  return {
    id: data.id,
    committeeId: data.committee_id,
    fullName: data.full_name,
    serviceNumber: data.service_number,
    rank: data.rank,
    appointment: data.appointment,
    roleInCommittee: data.role_in_committee,
    displayOrder: data.display_order,
    createdAt: data.created_at,
    updatedAt: data.updated_at,
  };
}

export async function deleteCommitteeMember(memberId: string): Promise<void> {
  const { error } = await supabase
    .from('committee_members')
    .delete()
    .eq('id', memberId);

  if (error) throw error;
}

export async function getCommitteeMembers(committeeId: string): Promise<CommitteeMember[]> {
  const { data, error } = await supabase
    .from('committee_members')
    .select('*')
    .eq('committee_id', committeeId)
    .order('display_order', { ascending: true })
    .order('full_name', { ascending: true });

  if (error) throw error;

  return (data || []).map((m) => ({
    id: m.id,
    committeeId: m.committee_id,
    fullName: m.full_name,
    serviceNumber: m.service_number,
    rank: m.rank,
    appointment: m.appointment,
    roleInCommittee: m.role_in_committee,
    displayOrder: m.display_order,
    createdAt: m.created_at,
    updatedAt: m.updated_at,
  })) as CommitteeMember[];
}
