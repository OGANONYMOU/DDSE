import { useState, useEffect, useCallback, useMemo } from 'react';
import {
  Archive,
  Upload,
  Trash2,
  ExternalLink,
  Search,
  Filter,
  Calendar,
  Shield,
  FileText,
  AlertTriangle,
  CheckCircle,
  X,
  FileCheck,
  Building,
  Clock,
  Download,
  Eye,
} from 'lucide-react';
import { toast } from 'sonner';
import PageHeader from '../components/ui/PageHeader';
import { useAuth } from '../context/AuthContext';
import { hasPermission } from '../lib/rbac';
import {
  getPolicies,
  createPolicy,
  deletePolicy,
  deletePolicies,
  uploadPolicyFile,
} from '../services/policies';
import type {
  PolicyDocument,
  PolicyClassification,
  PolicyStatus,
  PolicyFormData,
} from '../types/policies';
import {
  POLICY_CLASSIFICATIONS,
  POLICY_CATEGORIES,
  POLICY_STATUSES,
} from '../types/policies';

export default function PoliciesArchivePage() {
  const { user } = useAuth();

  // Role permissions
  const canView = hasPermission(user.roleCode, 'policies.view');
  const canUpload = hasPermission(user.roleCode, 'policies.upload');
  const canDelete = hasPermission(user.roleCode, 'policies.delete');

  // State
  const [policies, setPolicies] = useState<PolicyDocument[]>([]);
  const [loading, setLoading] = useState(true);
  const [searchQuery, setSearchQuery] = useState('');
  const [categoryFilter, setCategoryFilter] = useState<string>('');
  const [classificationFilter, setClassificationFilter] = useState<string>('');
  const [selectedIds, setSelectedIds] = useState<string[]>([]);
  const [activePolicy, setActivePolicy] = useState<PolicyDocument | null>(null);

  // Modals
  const [showUploadModal, setShowUploadModal] = useState(false);
  const [showViewModal, setShowViewModal] = useState(false);
  const [showDeleteConfirm, setShowDeleteConfirm] = useState(false);
  const [isSubmitting, setIsSubmitting] = useState(false);

  // Form State
  const [formData, setFormData] = useState<PolicyFormData>({
    policyNumber: '',
    title: '',
    promulgationDate: new Date().toISOString().split('T')[0],
    approvingAuthority: '',
    lastReviewDate: new Date().toISOString().split('T')[0],
    classification: 'RESTRICTED',
    category: 'Standard & Evaluation',
    status: 'active',
    summary: '',
  });
  const [selectedFile, setSelectedFile] = useState<File | null>(null);

  // Load policies
  const loadPolicies = useCallback(async () => {
    if (!canView) return;
    setLoading(true);
    try {
      const data = await getPolicies({
        searchQuery,
        category: categoryFilter || undefined,
        classification: (classificationFilter as PolicyClassification) || undefined,
      });
      setPolicies(data);
      // Update active policy if already selected
      if (activePolicy) {
        const found = data.find((p) => p.id === activePolicy.id);
        setActivePolicy(found || (data.length > 0 ? data[0] : null));
      } else if (data.length > 0) {
        setActivePolicy(data[0]);
      }
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to retrieve policy documents');
    } finally {
      setLoading(false);
    }
  }, [canView, searchQuery, categoryFilter, classificationFilter, activePolicy]);

  useEffect(() => {
    loadPolicies();
  }, [searchQuery, categoryFilter, classificationFilter]);

  // Handle single / multiple selection
  function toggleSelect(id: string, e?: React.MouseEvent) {
    if (e) e.stopPropagation();
    setSelectedIds((prev) =>
      prev.includes(id) ? prev.filter((item) => item !== id) : [...prev, id]
    );
  }

  function handleSelectRow(policy: PolicyDocument) {
    setActivePolicy(policy);
  }

  function toggleSelectAll() {
    if (selectedIds.length === policies.length) {
      setSelectedIds([]);
    } else {
      setSelectedIds(policies.map((p) => p.id));
    }
  }

  // Handle Upload
  async function handleUploadSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (!formData.title.trim()) {
      toast.error('Policy title is required');
      return;
    }
    if (!formData.policyNumber.trim()) {
      toast.error('Policy reference / standard serial number is required');
      return;
    }
    if (!formData.approvingAuthority.trim()) {
      toast.error('Approving authority is required');
      return;
    }

    setIsSubmitting(true);
    try {
      let fileMeta: { fileUrl: string; fileName: string; fileSize: number } | undefined;
      if (selectedFile) {
        fileMeta = await uploadPolicyFile(selectedFile);
      }

      const created = await createPolicy(formData, fileMeta);
      toast.success(`Policy "${created.policyNumber}" uploaded and archived.`);
      setShowUploadModal(false);
      resetForm();
      setActivePolicy(created);
      await loadPolicies();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to archive policy document');
    } finally {
      setIsSubmitting(false);
    }
  }

  // Handle Delete
  async function confirmDelete() {
    const targets = selectedIds.length > 0 ? selectedIds : (activePolicy ? [activePolicy.id] : []);
    if (targets.length === 0) return;

    setIsSubmitting(true);
    try {
      if (targets.length === 1) {
        await deletePolicy(targets[0]);
      } else {
        await deletePolicies(targets);
      }
      toast.success(`Removed ${targets.length} policy archive record(s).`);
      setSelectedIds([]);
      if (activePolicy && targets.includes(activePolicy.id)) {
        setActivePolicy(null);
      }
      setShowDeleteConfirm(false);
      await loadPolicies();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to delete policy records');
    } finally {
      setIsSubmitting(false);
    }
  }

  function resetForm() {
    setFormData({
      policyNumber: '',
      title: '',
      promulgationDate: new Date().toISOString().split('T')[0],
      approvingAuthority: '',
      lastReviewDate: new Date().toISOString().split('T')[0],
      classification: 'RESTRICTED',
      category: 'Standard & Evaluation',
      status: 'active',
      summary: '',
    });
    setSelectedFile(null);
  }

  function handleOpenActivePolicy() {
    if (!activePolicy) {
      toast.info('Please select a policy from the table to open.');
      return;
    }
    setShowViewModal(true);
  }

  // Access denied state for users below required rank/clearance
  if (!canView) {
    return (
      <div className="rounded-2xl border border-rose-500/20 bg-slate-950/80 p-12 text-center">
        <Shield className="mx-auto h-12 w-12 text-rose-400" />
        <h2 className="mt-4 text-base font-black uppercase tracking-[0.2em] text-white">
          Classified Policy Archive — Restricted Access
        </h2>
        <p className="mt-2 text-xs font-mono text-slate-400 max-w-md mx-auto">
          Access to the defense policies archive is restricted to authorized High Command,
          Executive Directorate, and Oversight authorities (Super Admin, Director, Commander, Admin, Auditor).
        </p>
      </div>
    );
  }

  return (
    <div className="space-y-6">
      {/* ── Page Header matching sketch ── */}
      <PageHeader
        title="POLICIES ARCHIVE"
        subtitle="Defense Directives, Promulgated Standards & Regulatory Doctrines"
        action={
          <div className="flex items-center gap-2">
            {canUpload && (
              <button
                type="button"
                onClick={() => {
                  resetForm();
                  setShowUploadModal(true);
                }}
                className="flex items-center gap-2 rounded-lg border border-sky-500/30 bg-sky-500/10 px-4 py-2 text-xs font-black uppercase tracking-wider text-sky-300 transition hover:bg-sky-500/20"
              >
                <Upload className="h-4 w-4" />
                Upload
              </button>
            )}

            {canDelete && (
              <button
                type="button"
                disabled={selectedIds.length === 0 && !activePolicy}
                onClick={() => setShowDeleteConfirm(true)}
                className={`flex items-center gap-2 rounded-lg border px-4 py-2 text-xs font-black uppercase tracking-wider transition ${
                  selectedIds.length > 0 || activePolicy
                    ? 'border-rose-500/40 bg-rose-500/10 text-rose-300 hover:bg-rose-500/20'
                    : 'border-slate-800 bg-slate-900/40 text-slate-600 cursor-not-allowed'
                }`}
              >
                <Trash2 className="h-4 w-4" />
                Delete {selectedIds.length > 0 ? `(${selectedIds.length})` : ''}
              </button>
            )}
          </div>
        }
      />

      {/* ── Section Container: LIST OF POLICIES ── */}
      <div className="rounded-xl border border-slate-800/80 bg-slate-950/70 p-5 shadow-2xl backdrop-blur-sm">
        {/* Section title as hand-drawn */}
        <div className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4 border-b border-slate-800/60 pb-4 mb-4">
          <div className="flex items-center gap-2.5">
            <div className="flex h-7 w-7 items-center justify-center rounded-lg border border-sky-500/30 bg-sky-500/10">
              <Archive className="h-3.5 w-3.5 text-sky-400" />
            </div>
            <div>
              <h2 className="text-sm font-black uppercase tracking-[0.2em] text-white">
                LIST OF POLICIES
              </h2>
              <p className="text-[10px] font-mono tracking-widest text-slate-500 uppercase">
                {policies.length} Registered Directive{policies.length === 1 ? '' : 's'}
              </p>
            </div>
          </div>

          {/* Quick Filters */}
          <div className="flex flex-wrap items-center gap-2 w-full sm:w-auto">
            <div className="relative min-w-[220px] flex-1 sm:flex-none">
              <Search className="absolute left-3 top-1/2 h-3.5 w-3.5 -translate-y-1/2 text-slate-500" />
              <input
                type="text"
                placeholder="Search policy, authority, serial..."
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                className="w-full rounded-lg border border-slate-800 bg-slate-900/80 pl-9 pr-3 py-1.5 text-xs text-white placeholder:text-slate-600 focus:border-sky-500/50 focus:outline-none"
              />
            </div>

            <select
              value={categoryFilter}
              onChange={(e) => setCategoryFilter(e.target.value)}
              className="rounded-lg border border-slate-800 bg-slate-900/80 px-2.5 py-1.5 text-xs text-slate-300 focus:border-sky-500/50 focus:outline-none"
            >
              <option value="">All Categories</option>
              {POLICY_CATEGORIES.map((c) => (
                <option key={c} value={c}>{c}</option>
              ))}
            </select>

            <select
              value={classificationFilter}
              onChange={(e) => setClassificationFilter(e.target.value)}
              className="rounded-lg border border-slate-800 bg-slate-900/80 px-2.5 py-1.5 text-xs text-slate-300 focus:border-sky-500/50 focus:outline-none"
            >
              <option value="">All Classifications</option>
              {POLICY_CLASSIFICATIONS.map((cl) => (
                <option key={cl} value={cl}>{cl}</option>
              ))}
            </select>
          </div>
        </div>

        {/* ── Table Layout (SER, TITLE, Date of Promulgation, Approving Authority, Date of Last Review) ── */}
        <div className="overflow-x-auto rounded-lg border border-slate-800/70 bg-slate-900/30">
          <table className="w-full border-collapse text-left text-xs">
            <thead>
              <tr className="border-b border-slate-800/80 bg-slate-900/80 text-[10px] font-black uppercase tracking-wider text-slate-400">
                <th className="w-10 px-3 py-3 text-center">
                  <input
                    type="checkbox"
                    checked={policies.length > 0 && selectedIds.length === policies.length}
                    onChange={toggleSelectAll}
                    className="rounded border-slate-700 bg-slate-800 text-sky-500 focus:ring-sky-500/30"
                  />
                </th>
                <th className="w-16 px-4 py-3 text-slate-300">SER</th>
                <th className="px-4 py-3 text-slate-300">TITLE</th>
                <th className="px-4 py-3 text-slate-300">Date of Promulgation</th>
                <th className="px-4 py-3 text-slate-300">Approving Authority</th>
                <th className="px-4 py-3 text-slate-300">Date of Last Review</th>
                <th className="px-4 py-3 text-right text-slate-300">Classification</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-800/50 font-mono">
              {loading ? (
                <tr>
                  <td colSpan={7} className="py-12 text-center text-slate-500">
                    <div className="flex items-center justify-center gap-2">
                      <Clock className="h-4 w-4 animate-spin text-sky-400" />
                      <span>Loading policy archive records...</span>
                    </div>
                  </td>
                </tr>
              ) : policies.length === 0 ? (
                <tr>
                  <td colSpan={7} className="py-12 text-center text-slate-500">
                    <FileText className="mx-auto h-8 w-8 text-slate-600 mb-2" />
                    <p className="font-sans text-sm">No policy directives found</p>
                    <p className="text-[10px] text-slate-600 mt-1">Adjust search filter or upload a new policy directive.</p>
                  </td>
                </tr>
              ) : (
                policies.map((policy, idx) => {
                  const isSelected = selectedIds.includes(policy.id);
                  const isActive = activePolicy?.id === policy.id;

                  return (
                    <tr
                      key={policy.id}
                      onClick={() => handleSelectRow(policy)}
                      onDoubleClick={() => {
                        setActivePolicy(policy);
                        setShowViewModal(true);
                      }}
                      className={`cursor-pointer transition duration-150 ${
                        isActive
                          ? 'bg-sky-500/15 text-white'
                          : isSelected
                          ? 'bg-slate-800/50 text-slate-200'
                          : 'text-slate-300 hover:bg-slate-800/30'
                      }`}
                    >
                      {/* Selection Checkbox */}
                      <td className="px-3 py-3.5 text-center" onClick={(e) => toggleSelect(policy.id, e)}>
                        <input
                          type="checkbox"
                          checked={isSelected}
                          onChange={() => {}}
                          className="rounded border-slate-700 bg-slate-800 text-sky-500 focus:ring-sky-500/30"
                        />
                      </td>

                      {/* SER (Serial Number 1, 2, 3...) */}
                      <td className="px-4 py-3.5 font-bold text-sky-400">
                        {idx + 1}
                      </td>

                      {/* TITLE */}
                      <td className="px-4 py-3.5 font-sans">
                        <div className="font-bold text-white tracking-wide">
                          {policy.title}
                        </div>
                        <div className="flex items-center gap-2 mt-0.5 text-[10px] font-mono text-slate-400">
                          <span className="text-sky-300/80">{policy.policyNumber}</span>
                          <span>•</span>
                          <span className="text-slate-500">{policy.category}</span>
                        </div>
                      </td>

                      {/* Date of Promulgation */}
                      <td className="px-4 py-3.5 text-slate-300 whitespace-nowrap">
                        <div className="flex items-center gap-1.5">
                          <Calendar className="h-3.5 w-3.5 text-slate-500" />
                          <span>{policy.promulgationDate}</span>
                        </div>
                      </td>

                      {/* Approving Authority */}
                      <td className="px-4 py-3.5 text-slate-200 font-sans font-medium whitespace-nowrap">
                        <div className="flex items-center gap-1.5">
                          <Building className="h-3.5 w-3.5 text-sky-400/70" />
                          <span>{policy.approvingAuthority}</span>
                        </div>
                      </td>

                      {/* Date of Last Review */}
                      <td className="px-4 py-3.5 text-slate-300 whitespace-nowrap">
                        <div className="flex items-center gap-1.5">
                          <Clock className="h-3.5 w-3.5 text-slate-500" />
                          <span>{policy.lastReviewDate}</span>
                        </div>
                      </td>

                      {/* Classification Badge */}
                      <td className="px-4 py-3.5 text-right whitespace-nowrap">
                        <span
                          className={`inline-block rounded px-2 py-0.5 text-[9px] font-black uppercase tracking-wider ${
                            policy.classification === 'TOP SECRET'
                              ? 'border border-purple-500/40 bg-purple-500/20 text-purple-300'
                              : policy.classification === 'SECRET'
                              ? 'border border-rose-500/40 bg-rose-500/20 text-rose-300'
                              : policy.classification === 'CONFIDENTIAL'
                              ? 'border border-blue-500/40 bg-blue-500/20 text-blue-300'
                              : policy.classification === 'RESTRICTED'
                              ? 'border border-amber-500/40 bg-amber-500/20 text-amber-300'
                              : 'border border-slate-700 bg-slate-800 text-slate-400'
                          }`}
                        >
                          {policy.classification}
                        </span>
                      </td>
                    </tr>
                  );
                })
              )}
            </tbody>
          </table>
        </div>

        {/* ── Bottom Controls: OPEN Button (as drawn in the wireframe) ── */}
        <div className="mt-5 flex flex-col sm:flex-row items-center justify-between gap-4 border-t border-slate-800/60 pt-4">
          <div className="flex items-center gap-3">
            <button
              type="button"
              onClick={handleOpenActivePolicy}
              disabled={!activePolicy}
              className={`flex items-center gap-2 rounded-lg border px-5 py-2.5 text-xs font-black uppercase tracking-widest transition shadow-lg ${
                activePolicy
                  ? 'border-sky-500/50 bg-sky-500/20 text-sky-200 hover:bg-sky-500/30'
                  : 'border-slate-800 bg-slate-900/40 text-slate-600 cursor-not-allowed'
              }`}
            >
              <Eye className="h-4 w-4 text-sky-400" />
              OPEN
            </button>

            {activePolicy && (
              <span className="text-xs font-mono text-slate-400">
                Selected: <span className="text-white font-semibold">{activePolicy.policyNumber}</span>
              </span>
            )}
          </div>

          <div className="text-[11px] font-mono text-slate-500">
            Tip: Double-click any row to instantly OPEN the policy dossier.
          </div>
        </div>
      </div>

      {/* ── View / Dossier Modal ── */}
      {showViewModal && activePolicy && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/80 p-4 backdrop-blur-sm animate-in fade-in duration-150">
          <div className="w-full max-w-2xl rounded-2xl border border-slate-800 bg-[#090d16] p-6 shadow-2xl space-y-5">
            <div className="flex items-start justify-between border-b border-slate-800/80 pb-4">
              <div>
                <div className="flex items-center gap-2">
                  <span className="rounded border border-sky-500/30 bg-sky-500/10 px-2 py-0.5 text-[10px] font-mono font-bold text-sky-300">
                    {activePolicy.policyNumber}
                  </span>
                  <span
                    className={`rounded px-2 py-0.5 text-[9px] font-black uppercase ${
                      activePolicy.classification === 'TOP SECRET'
                        ? 'bg-purple-500/20 text-purple-300'
                        : activePolicy.classification === 'SECRET'
                        ? 'bg-rose-500/20 text-rose-300'
                        : activePolicy.classification === 'CONFIDENTIAL'
                        ? 'bg-blue-500/20 text-blue-300'
                        : activePolicy.classification === 'RESTRICTED'
                        ? 'bg-amber-500/20 text-amber-300'
                        : 'bg-slate-800 text-slate-400'
                    }`}
                  >
                    {activePolicy.classification}
                  </span>
                </div>
                <h3 className="mt-2 text-base font-bold text-white">
                  {activePolicy.title}
                </h3>
              </div>
              <button
                type="button"
                onClick={() => setShowViewModal(false)}
                className="rounded-lg p-1.5 text-slate-400 hover:bg-slate-800 hover:text-white"
              >
                <X className="h-5 w-5" />
              </button>
            </div>

            {/* Policy Metadata Grid */}
            <div className="grid grid-cols-2 gap-4 rounded-xl border border-slate-800/60 bg-slate-900/40 p-4 text-xs font-mono">
              <div>
                <p className="text-[10px] text-slate-500 uppercase">Date of Promulgation</p>
                <p className="mt-1 font-semibold text-white">{activePolicy.promulgationDate}</p>
              </div>
              <div>
                <p className="text-[10px] text-slate-500 uppercase">Approving Authority</p>
                <p className="mt-1 font-semibold text-white">{activePolicy.approvingAuthority}</p>
              </div>
              <div>
                <p className="text-[10px] text-slate-500 uppercase">Date of Last Review</p>
                <p className="mt-1 font-semibold text-white">{activePolicy.lastReviewDate}</p>
              </div>
              <div>
                <p className="text-[10px] text-slate-500 uppercase">Functional Category</p>
                <p className="mt-1 font-semibold text-white">{activePolicy.category}</p>
              </div>
            </div>

            {/* Summary */}
            {activePolicy.summary && (
              <div>
                <p className="text-[10px] font-black uppercase tracking-wider text-slate-400 mb-1.5">
                  Policy Summary & Operational Scope
                </p>
                <p className="rounded-lg border border-slate-800/80 bg-slate-900/30 p-3 text-xs leading-relaxed text-slate-300">
                  {activePolicy.summary}
                </p>
              </div>
            )}

            {/* Document File / Download preview */}
            <div className="rounded-xl border border-slate-800/80 bg-slate-900/60 p-4 flex items-center justify-between">
              <div className="flex items-center gap-3">
                <div className="flex h-10 w-10 items-center justify-center rounded-lg border border-sky-500/30 bg-sky-500/10 text-sky-400">
                  <FileText className="h-5 w-5" />
                </div>
                <div>
                  <p className="text-xs font-bold text-white">
                    {activePolicy.fileName || `${activePolicy.policyNumber}.pdf`}
                  </p>
                  <p className="text-[10px] font-mono text-slate-500">
                    {activePolicy.fileSize
                      ? `${(activePolicy.fileSize / (1024 * 1024)).toFixed(2)} MB • Certified Archive`
                      : 'Standard Defense Document'}
                  </p>
                </div>
              </div>

              <a
                href={activePolicy.fileUrl || '#'}
                target="_blank"
                rel="noreferrer"
                download={activePolicy.fileName || 'policy-document.pdf'}
                className="flex items-center gap-2 rounded-lg border border-sky-500/40 bg-sky-500/20 px-3 py-2 text-xs font-black uppercase tracking-wider text-sky-200 hover:bg-sky-500/30 transition"
              >
                <Download className="h-3.5 w-3.5" />
                Download PDF
              </a>
            </div>

            <div className="flex justify-end pt-2">
              <button
                type="button"
                onClick={() => setShowViewModal(false)}
                className="rounded-lg border border-slate-800 bg-slate-800/60 px-4 py-2 text-xs font-semibold text-slate-300 hover:bg-slate-800"
              >
                Close
              </button>
            </div>
          </div>
        </div>
      )}

      {/* ── Upload Policy Modal ── */}
      {showUploadModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/80 p-4 backdrop-blur-sm animate-in fade-in duration-150">
          <div className="w-full max-w-xl rounded-2xl border border-slate-800 bg-[#090d16] p-6 shadow-2xl space-y-4">
            <div className="flex items-start justify-between border-b border-slate-800/80 pb-4">
              <div>
                <h3 className="text-sm font-black uppercase tracking-[0.15em] text-white">
                  Upload Policy Document
                </h3>
                <p className="text-[10px] font-mono text-slate-500">
                  Register a military directive, standard, or operational doctrine
                </p>
              </div>
              <button
                type="button"
                onClick={() => setShowUploadModal(false)}
                className="rounded-lg p-1.5 text-slate-400 hover:bg-slate-800 hover:text-white"
              >
                <X className="h-5 w-5" />
              </button>
            </div>

            <form onSubmit={handleUploadSubmit} className="space-y-4">
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="block text-[10px] font-black uppercase tracking-wider text-slate-400 mb-1">
                    Serial / Ref Number *
                  </label>
                  <input
                    type="text"
                    required
                    placeholder="e.g. DDSE/POL/2024/05"
                    value={formData.policyNumber}
                    onChange={(e) => setFormData({ ...formData, policyNumber: e.target.value })}
                    className="w-full rounded-lg border border-slate-800 bg-slate-900 px-3 py-2 text-xs text-white placeholder:text-slate-600 focus:border-sky-500 focus:outline-none"
                  />
                </div>

                <div>
                  <label className="block text-[10px] font-black uppercase tracking-wider text-slate-400 mb-1">
                    Classification
                  </label>
                  <select
                    value={formData.classification}
                    onChange={(e) => setFormData({ ...formData, classification: e.target.value as PolicyClassification })}
                    className="w-full rounded-lg border border-slate-800 bg-slate-900 px-3 py-2 text-xs text-white focus:border-sky-500 focus:outline-none"
                  >
                    {POLICY_CLASSIFICATIONS.map((c) => (
                      <option key={c} value={c}>{c}</option>
                    ))}
                  </select>
                </div>
              </div>

              <div>
                <label className="block text-[10px] font-black uppercase tracking-wider text-slate-400 mb-1">
                  Policy Title *
                </label>
                <input
                  type="text"
                  required
                  placeholder="Official Title of Policy / Directive"
                  value={formData.title}
                  onChange={(e) => setFormData({ ...formData, title: e.target.value })}
                  className="w-full rounded-lg border border-slate-800 bg-slate-900 px-3 py-2 text-xs text-white placeholder:text-slate-600 focus:border-sky-500 focus:outline-none"
                />
              </div>

              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="block text-[10px] font-black uppercase tracking-wider text-slate-400 mb-1">
                    Date of Promulgation *
                  </label>
                  <input
                    type="date"
                    required
                    value={formData.promulgationDate}
                    onChange={(e) => setFormData({ ...formData, promulgationDate: e.target.value })}
                    className="w-full rounded-lg border border-slate-800 bg-slate-900 px-3 py-2 text-xs text-white focus:border-sky-500 focus:outline-none"
                  />
                </div>

                <div>
                  <label className="block text-[10px] font-black uppercase tracking-wider text-slate-400 mb-1">
                    Date of Last Review *
                  </label>
                  <input
                    type="date"
                    required
                    value={formData.lastReviewDate}
                    onChange={(e) => setFormData({ ...formData, lastReviewDate: e.target.value })}
                    className="w-full rounded-lg border border-slate-800 bg-slate-900 px-3 py-2 text-xs text-white focus:border-sky-500 focus:outline-none"
                  />
                </div>
              </div>

              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="block text-[10px] font-black uppercase tracking-wider text-slate-400 mb-1">
                    Approving Authority *
                  </label>
                  <input
                    type="text"
                    required
                    placeholder="e.g. Chief of Defence Staff (CDS)"
                    value={formData.approvingAuthority}
                    onChange={(e) => setFormData({ ...formData, approvingAuthority: e.target.value })}
                    className="w-full rounded-lg border border-slate-800 bg-slate-900 px-3 py-2 text-xs text-white placeholder:text-slate-600 focus:border-sky-500 focus:outline-none"
                  />
                </div>

                <div>
                  <label className="block text-[10px] font-black uppercase tracking-wider text-slate-400 mb-1">
                    Category
                  </label>
                  <select
                    value={formData.category}
                    onChange={(e) => setFormData({ ...formData, category: e.target.value })}
                    className="w-full rounded-lg border border-slate-800 bg-slate-900 px-3 py-2 text-xs text-white focus:border-sky-500 focus:outline-none"
                  >
                    {POLICY_CATEGORIES.map((c) => (
                      <option key={c} value={c}>{c}</option>
                    ))}
                  </select>
                </div>
              </div>

              <div>
                <label className="block text-[10px] font-black uppercase tracking-wider text-slate-400 mb-1">
                  Summary / Scope
                </label>
                <textarea
                  rows={2}
                  placeholder="Brief synopsis of directive requirements and coverage..."
                  value={formData.summary}
                  onChange={(e) => setFormData({ ...formData, summary: e.target.value })}
                  className="w-full rounded-lg border border-slate-800 bg-slate-900 px-3 py-2 text-xs text-white placeholder:text-slate-600 focus:border-sky-500 focus:outline-none"
                />
              </div>

              {/* File Attachment Dropzone */}
              <div>
                <label className="block text-[10px] font-black uppercase tracking-wider text-slate-400 mb-1">
                  Document Attachment (PDF or DOC)
                </label>
                <div className="rounded-xl border border-dashed border-slate-700 bg-slate-900/50 p-4 text-center">
                  <input
                    type="file"
                    id="policy-file-input"
                    accept=".pdf,.doc,.docx"
                    onChange={(e) => {
                      if (e.target.files && e.target.files[0]) {
                        setSelectedFile(e.target.files[0]);
                      }
                    }}
                    className="hidden"
                  />
                  <label htmlFor="policy-file-input" className="cursor-pointer">
                    <Upload className="mx-auto h-6 w-6 text-sky-400 mb-1" />
                    {selectedFile ? (
                      <div className="text-xs text-sky-300 font-bold">
                        {selectedFile.name} ({(selectedFile.size / 1024).toFixed(0)} KB)
                      </div>
                    ) : (
                      <>
                        <p className="text-xs text-slate-300 font-semibold">
                          Click to select a policy file
                        </p>
                        <p className="text-[10px] text-slate-500 font-mono mt-0.5">
                          PDF, DOC, DOCX up to 50MB
                        </p>
                      </>
                    )}
                  </label>
                </div>
              </div>

              <div className="flex justify-end gap-2 pt-3 border-t border-slate-800/80">
                <button
                  type="button"
                  onClick={() => setShowUploadModal(false)}
                  className="rounded-lg border border-slate-800 bg-slate-800/60 px-4 py-2 text-xs font-semibold text-slate-300 hover:bg-slate-800"
                >
                  Cancel
                </button>
                <button
                  type="submit"
                  disabled={isSubmitting}
                  className="flex items-center gap-2 rounded-lg border border-sky-500/50 bg-sky-500/20 px-5 py-2 text-xs font-black uppercase tracking-wider text-sky-200 hover:bg-sky-500/30"
                >
                  {isSubmitting ? (
                    <>
                      <Clock className="h-4 w-4 animate-spin" />
                      Uploading...
                    </>
                  ) : (
                    <>
                      <FileCheck className="h-4 w-4" />
                      Save & Archive
                    </>
                  )}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* ── Delete Confirmation Dialog ── */}
      {showDeleteConfirm && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/80 p-4 backdrop-blur-sm animate-in fade-in duration-150">
          <div className="w-full max-w-md rounded-2xl border border-rose-500/30 bg-[#090d16] p-6 shadow-2xl space-y-4">
            <div className="flex items-center gap-3 text-rose-400">
              <AlertTriangle className="h-6 w-6" />
              <h3 className="text-sm font-black uppercase tracking-wider text-white">
                Confirm Policy Deletion
              </h3>
            </div>
            <p className="text-xs text-slate-300 leading-relaxed">
              Are you sure you want to permanently remove{' '}
              <span className="font-bold text-white">
                {selectedIds.length > 0 ? `${selectedIds.length} policy record(s)` : activePolicy?.policyNumber}
              </span>{' '}
              from the defense archive? This action cannot be reversed.
            </p>
            <div className="flex justify-end gap-2 pt-2 border-t border-slate-800">
              <button
                type="button"
                onClick={() => setShowDeleteConfirm(false)}
                className="rounded-lg border border-slate-800 bg-slate-800/60 px-4 py-2 text-xs font-semibold text-slate-300 hover:bg-slate-800"
              >
                Cancel
              </button>
              <button
                type="button"
                disabled={isSubmitting}
                onClick={confirmDelete}
                className="rounded-lg border border-rose-500/50 bg-rose-500/20 px-4 py-2 text-xs font-black uppercase tracking-wider text-rose-200 hover:bg-rose-500/30"
              >
                {isSubmitting ? 'Deleting...' : 'Confirm Delete'}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
