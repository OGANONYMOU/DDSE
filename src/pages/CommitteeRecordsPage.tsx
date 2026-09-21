import { useState, useEffect, useCallback } from 'react';
import { NavLink } from 'react-router-dom';
import {
  Users, Plus, Search, Filter, Calendar, Building2, Shield,
  ChevronDown, ChevronUp, X, Edit, Trash2, Eye, FileText,
  CheckCircle, Clock, AlertCircle,
} from 'lucide-react';
import { toast } from 'sonner';
import { useAuth } from '../context/AuthContext';
import { hasPermission } from '../lib/rbac';
import {
  getCommittees,
  getCommittee,
  createCommittee,
  updateCommittee,
  deleteCommittee,
  addCommitteeMember,
  updateCommitteeMember,
  deleteCommitteeMember,
  getCommitteeMembers,
  type Committee,
  type CommitteeMember,
  type CommitteeFilters,
  type CommitteeFormData,
  type CommitteeMemberFormData,
  COMMITTEE_ROLES,
  COMMITTEE_CLASSIFICATIONS,
  COMMITTEE_STATUSES,
} from '../services/committees';
import PageHeader from '../components/ui/PageHeader';

const DIRECTORATES = [
  { code: 'standard_evaluation', name: 'Standard & Evaluation' },
  { code: 'safety_manual', name: 'Safety & Manual' },
  { code: 'project_monitoring', name: 'Project Monitoring' },
];

export default function CommitteeRecordsPage() {
  const { user } = useAuth();
  const canManage = hasPermission(user.roleCode, 'personnel.manage');
  const canView = hasPermission(user.roleCode, 'personnel.view_all');

  const [committees, setCommittees] = useState<Committee[]>([]);
  const [loading, setLoading] = useState(true);
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const [searchQuery, setSearchQuery] = useState('');
  const [filters, setFilters] = useState<CommitteeFilters>({});
  const [showFilters, setShowFilters] = useState(false);

  // Modal states
  const [showCreateModal, setShowCreateModal] = useState(false);
  const [showEditModal, setShowEditModal] = useState(false);
  const [showViewModal, setShowViewModal] = useState(false);
  const [editingCommittee, setEditingCommittee] = useState<Committee | null>(null);

  // Form state
  const [formData, setFormData] = useState<CommitteeFormData>({
    title: '',
    committeeDate: '',
    reason: '',
    directorateCode: '',
    termsOfReference: '',
    classification: 'UNCLASSIFIED',
    status: 'active',
  });

  // Member management
  const [members, setMembers] = useState<CommitteeMemberFormData[]>([]);
  const [showMemberModal, setShowMemberModal] = useState(false);
  const [editingMember, setEditingMember] = useState<CommitteeMemberFormData | null>(null);

  const loadCommittees = useCallback(async () => {
    if (!canView) return;
    setLoading(true);
    try {
      const data = await getCommittees({ ...filters, searchQuery });
      setCommittees(data);
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to load committees');
    } finally {
      setLoading(false);
    }
  }, [canView, filters, searchQuery]);

  useEffect(() => {
    loadCommittees();
  }, [loadCommittees]);

  async function handleCreate(e: React.FormEvent) {
    e.preventDefault();
    try {
      const newCommittee = await createCommittee(formData, members);
      toast.success('Committee created successfully');
      setShowCreateModal(false);
      resetForm();
      await loadCommittees();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to create committee');
    }
  }

  async function handleUpdate(e: React.FormEvent) {
    e.preventDefault();
    if (!editingCommittee) return;
    try {
      await updateCommittee(editingCommittee.id, formData);
      toast.success('Committee updated successfully');
      setShowEditModal(false);
      resetForm();
      await loadCommittees();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to update committee');
    }
  }

  async function handleDelete(id: string) {
    if (!window.confirm('Are you sure you want to delete this committee? This action cannot be undone.')) return;
    try {
      await deleteCommittee(id);
      toast.success('Committee deleted successfully');
      if (selectedId === id) setSelectedId(null);
      await loadCommittees();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to delete committee');
    }
  }

  async function handleViewCommittee(id: string) {
    try {
      const committee = await getCommittee(id);
      setEditingCommittee(committee);
      setMembers(committee.members.map((m) => ({
        fullName: m.fullName,
        serviceNumber: m.serviceNumber,
        rank: m.rank,
        appointment: m.appointment,
        roleInCommittee: m.roleInCommittee,
        displayOrder: m.displayOrder,
      })));
      setShowViewModal(true);
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to load committee details');
    }
  }

  function resetForm() {
    setFormData({
      title: '',
      committeeDate: '',
      reason: '',
      directorateCode: '',
      termsOfReference: '',
      classification: 'UNCLASSIFIED',
      status: 'active',
    });
    setMembers([]);
    setEditingCommittee(null);
    setEditingMember(null);
  }

  function handleAddMember() {
    setEditingMember({
      fullName: '',
      serviceNumber: '',
      rank: '',
      appointment: '',
      roleInCommittee: 'Member',
      displayOrder: members.length,
    });
    setShowMemberModal(true);
  }

  function handleEditMember(index: number) {
    setEditingMember({ ...members[index] });
    setShowMemberModal(true);
  }

  function handleSaveMember() {
    if (!editingMember) return;
    if (editingMember.fullName.trim() === '') {
      toast.error('Member name is required');
      return;
    }

    if (editingMember === members[members.indexOf(editingMember)]) {
      // Update existing member
      const updated = [...members];
      updated[members.indexOf(editingMember)] = editingMember;
      setMembers(updated);
    } else {
      // Add new member
      setMembers([...members, { ...editingMember, displayOrder: members.length }]);
    }

    setShowMemberModal(false);
    setEditingMember(null);
  }

  function handleRemoveMember(index: number) {
    setMembers(members.filter((_, i) => i !== index));
  }

  if (!canView) {
    return (
      <div className="rounded-xl border border-slate-800 bg-slate-950/80 p-10 text-center">
        <Shield className="mx-auto h-8 w-8 text-rose-400/60" />
        <p className="mt-3 text-xs font-black uppercase tracking-widest text-slate-400">Restricted</p>
        <p className="mt-1 text-[11px] font-mono text-slate-600">Committee records are visible to authorized personnel only.</p>
      </div>
    );
  }

  return (
    <div className="space-y-6">
      <PageHeader
        title="Committee Records"
        subtitle="Manage committee meetings, membership, and terms of reference"
        action={
          canManage ? (
            <button
              type="button"
              onClick={() => {
                resetForm();
                setShowCreateModal(true);
              }}
              className="flex items-center gap-2 rounded-lg border border-sky-500/25 bg-sky-500/10 px-3 py-2 text-[10px] font-black uppercase tracking-wider text-sky-300 transition hover:bg-sky-500/15"
            >
              <Plus className="h-3.5 w-3.5" />
              New Committee
            </button>
          ) : undefined
        }
      />

      {/* Filters */}
      <div className="rounded-xl border border-slate-800/60 bg-slate-950/70 p-4">
        <div className="flex flex-wrap gap-3">
          <div className="relative flex-1 min-w-[200px]">
            <Search className="absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-500" />
            <input
              type="text"
              placeholder="Search committees..."
              value={searchQuery}
              onChange={(e) => setSearchQuery(e.target.value)}
              className="w-full rounded-lg border border-slate-800/80 bg-slate-900/60 pl-9 pr-3 py-2 text-sm text-white placeholder:text-slate-600 focus:border-sky-500/40 focus:outline-none"
            />
          </div>
          <button
            type="button"
            onClick={() => setShowFilters(!showFilters)}
            className="flex items-center gap-2 rounded-lg border border-slate-800/80 bg-slate-900/60 px-3 py-2 text-sm text-white hover:border-sky-500/40"
          >
            <Filter className="h-4 w-4" />
            Filters
            {showFilters ? <ChevronUp className="h-4 w-4" /> : <ChevronDown className="h-4 w-4" />}
          </button>
        </div>

        {showFilters && (
          <div className="mt-4 grid gap-3 sm:grid-cols-4">
            <div>
              <label className="mb-1 block text-[10px] font-black uppercase tracking-wider text-slate-500">Directorate</label>
              <select
                value={filters.directorateCode || ''}
                onChange={(e) => setFilters({ ...filters, directorateCode: e.target.value || undefined })}
                className="w-full rounded-lg border border-slate-800/80 bg-slate-900/60 px-3 py-2 text-sm text-white focus:border-sky-500/40 focus:outline-none"
              >
                <option value="">All Directorates</option>
                {DIRECTORATES.map((d) => (
                  <option key={d.code} value={d.code}>{d.name}</option>
                ))}
              </select>
            </div>
            <div>
              <label className="mb-1 block text-[10px] font-black uppercase tracking-wider text-slate-500">Status</label>
              <select
                value={filters.status || ''}
                onChange={(e) => setFilters({ ...filters, status: e.target.value || undefined })}
                className="w-full rounded-lg border border-slate-800/80 bg-slate-900/60 px-3 py-2 text-sm text-white focus:border-sky-500/40 focus:outline-none"
              >
                <option value="">All Status</option>
                {COMMITTEE_STATUSES.map((s) => (
                  <option key={s} value={s}>{s.charAt(0).toUpperCase() + s.slice(1)}</option>
                ))}
              </select>
            </div>
            <div>
              <label className="mb-1 block text-[10px] font-black uppercase tracking-wider text-slate-500">Year</label>
              <input
                type="number"
                placeholder="Year"
                value={filters.year || ''}
                onChange={(e) => setFilters({ ...filters, year: e.target.value ? parseInt(e.target.value) : undefined })}
                className="w-full rounded-lg border border-slate-800/80 bg-slate-900/60 px-3 py-2 text-sm text-white placeholder:text-slate-600 focus:border-sky-500/40 focus:outline-none"
              />
            </div>
            <div>
              <label className="mb-1 block text-[10px] font-black uppercase tracking-wider text-slate-500">Month</label>
              <input
                type="number"
                placeholder="Month (1-12)"
                min="1"
                max="12"
                value={filters.month || ''}
                onChange={(e) => setFilters({ ...filters, month: e.target.value ? parseInt(e.target.value) : undefined })}
                className="w-full rounded-lg border border-slate-800/80 bg-slate-900/60 px-3 py-2 text-sm text-white placeholder:text-slate-600 focus:border-sky-500/40 focus:outline-none"
              />
            </div>
          </div>
        )}
      </div>

      {/* Committee List */}
      {loading ? (
        <div className="flex h-64 items-center justify-center rounded-xl border border-slate-800/60 bg-slate-950/40">
          <Clock className="h-8 w-8 animate-pulse text-sky-400/40" />
        </div>
      ) : committees.length === 0 ? (
        <div className="rounded-xl border border-slate-800/60 bg-slate-950/40 p-10 text-center">
          <Users className="mx-auto h-12 w-12 text-slate-600" />
          <p className="mt-3 text-sm text-slate-500">No committees found</p>
          {canManage && (
            <button
              type="button"
              onClick={() => {
                resetForm();
                setShowCreateModal(true);
              }}
              className="mt-4 text-sm text-sky-400 hover:text-sky-300"
            >
              Create your first committee
            </button>
          )}
        </div>
      ) : (
        <div className="grid gap-3">
          {committees.map((committee) => (
            <div
              key={committee.id}
              className="rounded-xl border border-slate-800/60 bg-slate-950/70 p-4 hover:border-sky-500/30 transition"
            >
              <div className="flex items-start justify-between gap-4">
                <div className="flex-1">
                  <div className="flex items-center gap-2 mb-2">
                    <h3 className="text-sm font-bold text-white">{committee.title}</h3>
                    <span className={`rounded-full border px-2 py-0.5 text-[9px] font-black uppercase ${
                      committee.status === 'active' ? 'border-emerald-500/30 bg-emerald-500/10 text-emerald-400' :
                      committee.status === 'archived' ? 'border-slate-500/30 bg-slate-500/10 text-slate-400' :
                      'border-rose-500/30 bg-rose-500/10 text-rose-400'
                    }`}>
                      {committee.status}
                    </span>
                    <span className={`rounded border px-2 py-0.5 text-[9px] font-black uppercase ${
                      committee.classification === 'UNCLASSIFIED' ? 'border-slate-500/30 bg-slate-500/10 text-slate-400' :
                      committee.classification === 'RESTRICTED' ? 'border-amber-500/30 bg-amber-500/10 text-amber-400' :
                      committee.classification === 'CONFIDENTIAL' ? 'border-blue-500/30 bg-blue-500/10 text-blue-400' :
                      committee.classification === 'SECRET' ? 'border-rose-500/30 bg-rose-500/10 text-rose-400' :
                      'border-purple-500/30 bg-purple-500/10 text-purple-400'
                    }`}>
                      {committee.classification}
                    </span>
                  </div>
                  <div className="flex flex-wrap gap-4 text-xs text-slate-500">
                    <span className="flex items-center gap-1">
                      <Calendar className="h-3 w-3" />
                      {new Date(committee.committeeDate).toLocaleDateString()}
                    </span>
                    <span className="flex items-center gap-1">
                      <Building2 className="h-3 w-3" />
                      {DIRECTORATES.find((d) => d.code === committee.directorateCode)?.name || committee.directorateCode}
                    </span>
                    <span className="flex items-center gap-1">
                      <Users className="h-3 w-3" />
                      {committee.memberCount || 0} members
                    </span>
                  </div>
                  <p className="mt-2 text-xs text-slate-400 line-clamp-2">{committee.reason}</p>
                </div>
                <div className="flex gap-2">
                  <button
                    type="button"
                    onClick={() => handleViewCommittee(committee.id)}
                    className="p-2 rounded-lg border border-slate-800/80 bg-slate-900/60 text-slate-400 hover:border-sky-500/40 hover:text-sky-300"
                  >
                    <Eye className="h-4 w-4" />
                  </button>
                  {canManage && (
                    <>
                      <button
                        type="button"
                        onClick={() => {
                          const committeeData = committees.find((c) => c.id === committee.id);
                          if (committeeData) {
                            setEditingCommittee(committeeData);
                            setFormData({
                              title: committeeData.title,
                              committeeDate: committeeData.committeeDate,
                              reason: committeeData.reason,
                              directorateCode: committeeData.directorateCode,
                              termsOfReference: committeeData.termsOfReference,
                              classification: committeeData.classification,
                              status: committeeData.status,
                            });
                            setShowEditModal(true);
                          }
                        }}
                        className="p-2 rounded-lg border border-slate-800/80 bg-slate-900/60 text-slate-400 hover:border-sky-500/40 hover:text-sky-300"
                      >
                        <Edit className="h-4 w-4" />
                      </button>
                      <button
                        type="button"
                        onClick={() => handleDelete(committee.id)}
                        className="p-2 rounded-lg border border-slate-800/80 bg-slate-900/60 text-slate-400 hover:border-rose-500/40 hover:text-rose-300"
                      >
                        <Trash2 className="h-4 w-4" />
                      </button>
                    </>
                  )}
                </div>
              </div>
            </div>
          ))}
        </div>
      )}

      {/* Create/Edit Modal */}
      {(showCreateModal || showEditModal) && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/80 px-4 backdrop-blur-md">
          <div className="relative w-full max-w-2xl overflow-hidden rounded-xl border border-sky-500/20 bg-[#040810] shadow-2xl">
            <div className="absolute inset-x-0 top-0 h-[2px] bg-sky-500" />
            <div className="flex items-center justify-between border-b border-slate-800/60 px-6 py-4">
              <h3 className="text-[11px] font-black uppercase tracking-widest text-white">
                {showCreateModal ? 'Create Committee' : 'Edit Committee'}
              </h3>
              <button
                type="button"
                onClick={() => {
                  setShowCreateModal(false);
                  setShowEditModal(false);
                  resetForm();
                }}
                className="rounded-lg bg-slate-900 p-1.5 text-slate-400 hover:text-white"
              >
                <X className="h-4 w-4" />
              </button>
            </div>
            <form onSubmit={showCreateModal ? handleCreate : handleUpdate} className="max-h-[70vh] overflow-y-auto p-6 space-y-4">
              <div>
                <label className="mb-1.5 block text-[10px] font-black uppercase tracking-wider text-slate-500">Title</label>
                <input
                  type="text"
                  value={formData.title}
                  onChange={(e) => setFormData({ ...formData, title: e.target.value })}
                  placeholder="Committee title"
                  className="w-full rounded-lg border border-slate-700/60 bg-slate-900/60 px-3 py-2.5 text-[12px] text-white placeholder:text-slate-600 focus:border-sky-500/40 focus:outline-none"
                  required
                />
              </div>
              <div className="grid grid-cols-2 gap-4">
                <div>
                  <label className="mb-1.5 block text-[10px] font-black uppercase tracking-wider text-slate-500">Committee Date</label>
                  <input
                    type="date"
                    value={formData.committeeDate}
                    onChange={(e) => setFormData({ ...formData, committeeDate: e.target.value })}
                    className="w-full rounded-lg border border-slate-700/60 bg-slate-900/60 px-3 py-2.5 text-[12px] text-white focus:border-sky-500/40 focus:outline-none"
                    required
                  />
                </div>
                <div>
                  <label className="mb-1.5 block text-[10px] font-black uppercase tracking-wider text-slate-500">Directorate</label>
                  <select
                    value={formData.directorateCode}
                    onChange={(e) => setFormData({ ...formData, directorateCode: e.target.value })}
                    className="w-full rounded-lg border border-slate-700/60 bg-slate-900/60 px-3 py-2.5 text-[12px] text-white focus:border-sky-500/40 focus:outline-none"
                    required
                  >
                    <option value="">Select directorate</option>
                    {DIRECTORATES.map((d) => (
                      <option key={d.code} value={d.code}>{d.name}</option>
                    ))}
                  </select>
                </div>
              </div>
              <div>
                <label className="mb-1.5 block text-[10px] font-black uppercase tracking-wider text-slate-500">Reason</label>
                <textarea
                  value={formData.reason}
                  onChange={(e) => setFormData({ ...formData, reason: e.target.value })}
                  placeholder="Purpose or reason for establishing this committee"
                  rows={2}
                  className="w-full resize-none rounded-lg border border-slate-700/60 bg-slate-900/60 px-3 py-2.5 text-[12px] text-white placeholder:text-slate-600 focus:border-sky-500/40 focus:outline-none"
                  required
                />
              </div>
              <div>
                <label className="mb-1.5 block text-[10px] font-black uppercase tracking-wider text-slate-500">Terms of Reference</label>
                <textarea
                  value={formData.termsOfReference}
                  onChange={(e) => setFormData({ ...formData, termsOfReference: e.target.value })}
                  placeholder="Official terms of reference (optional)"
                  rows={3}
                  className="w-full resize-none rounded-lg border border-slate-700/60 bg-slate-900/60 px-3 py-2.5 text-[12px] text-white placeholder:text-slate-600 focus:border-sky-500/40 focus:outline-none"
                />
              </div>
              <div className="grid grid-cols-2 gap-4">
                <div>
                  <label className="mb-1.5 block text-[10px] font-black uppercase tracking-wider text-slate-500">Classification</label>
                  <select
                    value={formData.classification}
                    onChange={(e) => setFormData({ ...formData, classification: e.target.value as any })}
                    className="w-full rounded-lg border border-slate-700/60 bg-slate-900/60 px-3 py-2.5 text-[12px] text-white focus:border-sky-500/40 focus:outline-none"
                  >
                    {COMMITTEE_CLASSIFICATIONS.map((c) => (
                      <option key={c} value={c}>{c}</option>
                    ))}
                  </select>
                </div>
                <div>
                  <label className="mb-1.5 block text-[10px] font-black uppercase tracking-wider text-slate-500">Status</label>
                  <select
                    value={formData.status}
                    onChange={(e) => setFormData({ ...formData, status: e.target.value as any })}
                    className="w-full rounded-lg border border-slate-700/60 bg-slate-900/60 px-3 py-2.5 text-[12px] text-white focus:border-sky-500/40 focus:outline-none"
                  >
                    {COMMITTEE_STATUSES.map((s) => (
                      <option key={s} value={s}>{s.charAt(0).toUpperCase() + s.slice(1)}</option>
                    ))}
                  </select>
                </div>
              </div>

              {/* Members Section */}
              <div className="border-t border-slate-800/40 pt-4">
                <div className="flex items-center justify-between mb-3">
                  <label className="text-[10px] font-black uppercase tracking-wider text-slate-500">Committee Members</label>
                  <button
                    type="button"
                    onClick={handleAddMember}
                    className="flex items-center gap-1 text-[10px] text-sky-400 hover:text-sky-300"
                  >
                    <Plus className="h-3 w-3" />
                    Add Member
                  </button>
                </div>
                {members.length === 0 ? (
                  <p className="text-xs text-slate-500">No members added yet</p>
                ) : (
                  <div className="space-y-2">
                    {members.map((member, index) => (
                      <div key={index} className="flex items-center justify-between rounded-lg border border-slate-800/80 bg-slate-900/60 px-3 py-2">
                        <div className="flex-1">
                          <p className="text-xs font-semibold text-white">{member.fullName}</p>
                          <p className="text-[10px] text-slate-500">{member.roleInCommittee}</p>
                        </div>
                        <div className="flex gap-1">
                          <button
                            type="button"
                            onClick={() => handleEditMember(index)}
                            className="p-1 rounded text-slate-400 hover:text-sky-300"
                          >
                            <Edit className="h-3 w-3" />
                          </button>
                          <button
                            type="button"
                            onClick={() => handleRemoveMember(index)}
                            className="p-1 rounded text-slate-400 hover:text-rose-300"
                          >
                            <Trash2 className="h-3 w-3" />
                          </button>
                        </div>
                      </div>
                    ))}
                  </div>
                )}
              </div>

              <div className="flex justify-end gap-2 pt-4 border-t border-slate-800/40">
                <button
                  type="button"
                  onClick={() => {
                    setShowCreateModal(false);
                    setShowEditModal(false);
                    resetForm();
                  }}
                  className="rounded-lg border border-slate-700/60 bg-slate-900/40 px-4 py-2 text-[10px] font-black uppercase tracking-wider text-slate-400 transition hover:text-slate-200"
                >
                  Cancel
                </button>
                <button
                  type="submit"
                  className="flex items-center gap-2 rounded-lg border border-sky-500/30 bg-sky-500/15 px-4 py-2 text-[10px] font-black uppercase tracking-wider text-sky-300 transition hover:bg-sky-500/25"
                >
                  <CheckCircle className="h-3 w-3" />
                  {showCreateModal ? 'Create Committee' : 'Update Committee'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* Member Modal */}
      {showMemberModal && editingMember && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/80 px-4 backdrop-blur-md">
          <div className="relative w-full max-w-md overflow-hidden rounded-xl border border-sky-500/20 bg-[#040810] shadow-2xl">
            <div className="absolute inset-x-0 top-0 h-[2px] bg-sky-500" />
            <div className="flex items-center justify-between border-b border-slate-800/60 px-6 py-4">
              <h3 className="text-[11px] font-black uppercase tracking-widest text-white">
                {members.includes(editingMember) ? 'Edit Member' : 'Add Member'}
              </h3>
              <button
                type="button"
                onClick={() => {
                  setShowMemberModal(false);
                  setEditingMember(null);
                }}
                className="rounded-lg bg-slate-900 p-1.5 text-slate-400 hover:text-white"
              >
                <X className="h-4 w-4" />
              </button>
            </div>
            <div className="p-6 space-y-4">
              <div>
                <label className="mb-1.5 block text-[10px] font-black uppercase tracking-wider text-slate-500">Full Name</label>
                <input
                  type="text"
                  value={editingMember.fullName}
                  onChange={(e) => setEditingMember({ ...editingMember, fullName: e.target.value })}
                  placeholder="Member full name"
                  className="w-full rounded-lg border border-slate-700/60 bg-slate-900/60 px-3 py-2.5 text-[12px] text-white placeholder:text-slate-600 focus:border-sky-500/40 focus:outline-none"
                  required
                />
              </div>
              <div className="grid grid-cols-2 gap-4">
                <div>
                  <label className="mb-1.5 block text-[10px] font-black uppercase tracking-wider text-slate-500">Service Number</label>
                  <input
                    type="text"
                    value={editingMember.serviceNumber}
                    onChange={(e) => setEditingMember({ ...editingMember, serviceNumber: e.target.value })}
                    placeholder="Service number"
                    className="w-full rounded-lg border border-slate-700/60 bg-slate-900/60 px-3 py-2.5 text-[12px] text-white placeholder:text-slate-600 focus:border-sky-500/40 focus:outline-none"
                  />
                </div>
                <div>
                  <label className="mb-1.5 block text-[10px] font-black uppercase tracking-wider text-slate-500">Rank</label>
                  <input
                    type="text"
                    value={editingMember.rank}
                    onChange={(e) => setEditingMember({ ...editingMember, rank: e.target.value })}
                    placeholder="Rank"
                    className="w-full rounded-lg border border-slate-700/60 bg-slate-900/60 px-3 py-2.5 text-[12px] text-white placeholder:text-slate-600 focus:border-sky-500/40 focus:outline-none"
                  />
                </div>
              </div>
              <div>
                <label className="mb-1.5 block text-[10px] font-black uppercase tracking-wider text-slate-500">Appointment</label>
                <input
                  type="text"
                  value={editingMember.appointment}
                  onChange={(e) => setEditingMember({ ...editingMember, appointment: e.target.value })}
                  placeholder="Current appointment"
                  className="w-full rounded-lg border border-slate-700/60 bg-slate-900/60 px-3 py-2.5 text-[12px] text-white placeholder:text-slate-600 focus:border-sky-500/40 focus:outline-none"
                  required
                />
              </div>
              <div>
                <label className="mb-1.5 block text-[10px] font-black uppercase tracking-wider text-slate-500">Role in Committee</label>
                <select
                  value={editingMember.roleInCommittee}
                  onChange={(e) => setEditingMember({ ...editingMember, roleInCommittee: e.target.value })}
                  className="w-full rounded-lg border border-slate-700/60 bg-slate-900/60 px-3 py-2.5 text-[12px] text-white focus:border-sky-500/40 focus:outline-none"
                  required
                >
                  {COMMITTEE_ROLES.map((role) => (
                    <option key={role} value={role}>{role}</option>
                  ))}
                </select>
              </div>
              <div className="flex justify-end gap-2 pt-4">
                <button
                  type="button"
                  onClick={() => {
                    setShowMemberModal(false);
                    setEditingMember(null);
                  }}
                  className="rounded-lg border border-slate-700/60 bg-slate-900/40 px-4 py-2 text-[10px] font-black uppercase tracking-wider text-slate-400 transition hover:text-slate-200"
                >
                  Cancel
                </button>
                <button
                  type="button"
                  onClick={handleSaveMember}
                  className="flex items-center gap-2 rounded-lg border border-sky-500/30 bg-sky-500/15 px-4 py-2 text-[10px] font-black uppercase tracking-wider text-sky-300 transition hover:bg-sky-500/25"
                >
                  <CheckCircle className="h-3 w-3" />
                  Save Member
                </button>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* View Modal */}
      {showViewModal && editingCommittee && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/80 px-4 backdrop-blur-md">
          <div className="relative w-full max-w-3xl overflow-hidden rounded-xl border border-sky-500/20 bg-[#040810] shadow-2xl">
            <div className="absolute inset-x-0 top-0 h-[2px] bg-sky-500" />
            <div className="flex items-center justify-between border-b border-slate-800/60 px-6 py-4">
              <h3 className="text-[11px] font-black uppercase tracking-widest text-white">Committee Details</h3>
              <button
                type="button"
                onClick={() => {
                  setShowViewModal(false);
                  setEditingCommittee(null);
                }}
                className="rounded-lg bg-slate-900 p-1.5 text-slate-400 hover:text-white"
              >
                <X className="h-4 w-4" />
              </button>
            </div>
            <div className="max-h-[70vh] overflow-y-auto p-6 space-y-4">
              <div>
                <h4 className="text-sm font-bold text-white mb-2">{editingCommittee.title}</h4>
                <div className="flex flex-wrap gap-4 text-xs text-slate-500">
                  <span className="flex items-center gap-1">
                    <Calendar className="h-3 w-3" />
                    {new Date(editingCommittee.committeeDate).toLocaleDateString()}
                  </span>
                  <span className="flex items-center gap-1">
                    <Building2 className="h-3 w-3" />
                    {DIRECTORATES.find((d) => d.code === editingCommittee.directorateCode)?.name}
                  </span>
                  <span className={`rounded border px-2 py-0.5 text-[9px] font-black uppercase ${
                    editingCommittee.classification === 'UNCLASSIFIED' ? 'border-slate-500/30 bg-slate-500/10 text-slate-400' :
                    editingCommittee.classification === 'RESTRICTED' ? 'border-amber-500/30 bg-amber-500/10 text-amber-400' :
                    editingCommittee.classification === 'CONFIDENTIAL' ? 'border-blue-500/30 bg-blue-500/10 text-blue-400' :
                    editingCommittee.classification === 'SECRET' ? 'border-rose-500/30 bg-rose-500/10 text-rose-400' :
                    'border-purple-500/30 bg-purple-500/10 text-purple-400'
                  }`}>
                    {editingCommittee.classification}
                  </span>
                </div>
              </div>
              <div>
                <label className="mb-1 block text-[10px] font-black uppercase tracking-wider text-slate-500">Reason</label>
                <p className="text-sm text-slate-300">{editingCommittee.reason}</p>
              </div>
              {editingCommittee.termsOfReference && (
                <div>
                  <label className="mb-1 block text-[10px] font-black uppercase tracking-wider text-slate-500">Terms of Reference</label>
                  <p className="text-sm text-slate-300 whitespace-pre-wrap">{editingCommittee.termsOfReference}</p>
                </div>
              )}
              <div>
                <label className="mb-2 block text-[10px] font-black uppercase tracking-wider text-slate-500">Members ({members.length})</label>
                {members.length === 0 ? (
                  <p className="text-xs text-slate-500">No members recorded</p>
                ) : (
                  <div className="space-y-2">
                    {members.map((member, index) => (
                      <div key={index} className="flex items-center justify-between rounded-lg border border-slate-800/80 bg-slate-900/60 px-3 py-2">
                        <div>
                          <p className="text-xs font-semibold text-white">{member.fullName}</p>
                          <div className="flex gap-2 text-[10px] text-slate-500">
                            {member.serviceNumber && <span>{member.serviceNumber}</span>}
                            {member.rank && <span>{member.rank}</span>}
                            {member.appointment && <span>{member.appointment}</span>}
                          </div>
                        </div>
                        <span className="text-[10px] font-semibold text-sky-400">{member.roleInCommittee}</span>
                      </div>
                    ))}
                  </div>
                )}
              </div>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
