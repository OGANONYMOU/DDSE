import { useState, useEffect, useCallback, useMemo } from 'react';
import { NavLink } from 'react-router-dom';
import {
  ClipboardCheck, Plus, Fingerprint, Layers3, FileQuestion, ShieldCheck,
  ArrowRight, ArrowLeft, Building2,
} from 'lucide-react';
import { toast } from 'sonner';
import { useAuth } from '../context/AuthContext';
import {
  createInspection,
  getInspectionDetail,
  getModules,
  listEvaluationTargets,
  listInspections,
} from '../lib/api';
import type {
  EvaluationTarget, EvaluationTargetCategory,
  InspectionDetail, InspectionSummary, ModuleDefinition,
} from '../types/platform';
import { statusLabel, statusColor, scoreColor } from '../lib/inspectionStatus';
import TacticalAssessment from '../components/TacticalAssessment';
import PageHeader from '../components/ui/PageHeader';

// The 8 canonical Evaluation Areas, in display order, per the DDSE evaluation
// handbook. Other module rows (e.g. legacy 'magazine', 'jtf_readiness') may
// still exist in the database for historical evaluations and stay browsable
// in the list filter below, but only these 8 are offered when starting a
// *new* evaluation.
const EVALUATION_AREA_CODES = [
  'general_security', 'personnel', 'hazard_safety', 'armoury',
  'equipment_serviceability', 'surveillance', 'threats', 'evaluation_plan',
];

const TARGET_CATEGORIES: Array<{ value: EvaluationTargetCategory; label: string }> = [
  { value: 'dhq',               label: 'DHQ' },
  { value: 'dhq_establishment', label: 'DHQ Establishments' },
  { value: 'jtf_operation',     label: 'JTF / DHQ-Led Operations' },
];

function timeAgo(ts: number): string {
  if (!ts) return '';
  const mins = Math.floor((Date.now() - ts) / 60000);
  if (mins < 1) return 'just now';
  if (mins < 60) return `${mins}m ago`;
  const hrs = Math.floor(mins / 60);
  if (hrs < 24) return `${hrs}h ago`;
  return `${Math.floor(hrs / 24)}d ago`;
}

export default function InspectionsPage() {
  const { user } = useAuth();
  const [modules, setModules]          = useState<ModuleDefinition[]>([]);
  const [targets, setTargets]          = useState<EvaluationTarget[]>([]);
  const [inspections, setInspections]  = useState<InspectionSummary[]>([]);
  const [activeModule, setActiveModule]= useState('');
  const [selectedId, setSelectedId]   = useState<string | null>(null);
  const [detail, setDetail]            = useState<InspectionDetail | null>(null);
  const [loading, setLoading]          = useState(true);

  // ── Start-new-evaluation wizard: Category → Target → Evaluation Area → Title ──
  const [wizardOpen,     setWizardOpen]     = useState(false);
  const [wizardCategory, setWizardCategory] = useState<EvaluationTargetCategory | ''>('');
  const [wizardTargetId, setWizardTargetId] = useState('');
  const [wizardAreaCode, setWizardAreaCode] = useState('');
  const [newTitle,       setNewTitle]       = useState('');

  const load = useCallback(async (moduleCode: string) => {
    const [moduleList, targetList, inspList] = await Promise.all([
      getModules(),
      listEvaluationTargets(),
      listInspections(moduleCode || undefined),
    ]);

    const normalized = (moduleList as unknown as Array<Record<string, unknown>>).map((m) => ({
      id:             String(m.id ?? m.code ?? ''),
      moduleCode:     String(m.moduleCode ?? m.code ?? ''),
      title:          String(m.title ?? m.label ?? ''),
      classification: String(m.classification ?? 'general'),
      description:    String(m.description ?? ''),
    })) as ModuleDefinition[];

    setModules(normalized);
    setTargets(targetList);

    const mapped = (inspList as unknown as Array<Record<string, unknown>>).map((i) => ({
      _id:               String(i._id ?? i.id ?? ''),
      title:             String(i.title ?? ''),
      moduleCode:        String(i.moduleCode ?? ''),
      status:            String(i.status ?? 'draft'),
      scoreOverall:      Number(i.scoreOverall ?? 0),
      complianceBand:    String(i.complianceBand ?? 'N/A'),
      riskLevel:         String(i.riskLevel ?? 'LOW'),
      completionPercent: Number(i.completionPercent ?? 0),
      directorateCode:   String(i.directorateCode ?? ''),
      unitCode:          String(i.unitCode ?? ''),
      targetName:        i.targetName ? String(i.targetName) : null,
      updatedAt:         Number(i.updatedAt ?? 0),
    }));

    setInspections(mapped.sort((a, b) => b.updatedAt - a.updatedAt));
  }, []);

  useEffect(() => {
    let cancelled = false;
    load(activeModule)
      .catch((err: Error) => toast.error(err.message))
      .finally(() => { if (!cancelled) setLoading(false); });
    return () => { cancelled = true; };
  }, [activeModule, load]);

  useEffect(() => {
    if (!selectedId) { setDetail(null); return; }
    let cancelled = false;
    getInspectionDetail(selectedId)
      .then((d) => { if (!cancelled) setDetail(d as InspectionDetail); })
      .catch((err: Error) => toast.error(err.message));
    return () => { cancelled = true; };
  }, [selectedId]);

  const moduleTitleByCode = useMemo(
    () => Object.fromEntries(modules.map((m) => [m.moduleCode, m.title])),
    [modules],
  );

  const evaluationAreas = useMemo(
    () => EVALUATION_AREA_CODES
      .map((code) => modules.find((m) => m.moduleCode === code))
      .filter((m): m is ModuleDefinition => Boolean(m)),
    [modules],
  );

  const targetsByCategory = useMemo(() => {
    const map: Record<string, EvaluationTarget[]> = {};
    for (const t of targets) (map[t.category] ??= []).push(t);
    for (const list of Object.values(map)) list.sort((a, b) => a.displayOrder - b.displayOrder);
    return map;
  }, [targets]);

  const wizardTarget = targets.find((t) => t.id === wizardTargetId) ?? null;
  const wizardArea = evaluationAreas.find((m) => m.moduleCode === wizardAreaCode) ?? null;
  const isSuperAdmin = user.isPlatformOwner || user.roleCode === 'platform_owner' || user.roleCode === 'super_admin';

  function resetWizard() {
    setWizardOpen(false);
    setWizardCategory('');
    setWizardTargetId('');
    setWizardAreaCode('');
    setNewTitle('');
  }

  async function handleCreate() {
    if (!newTitle.trim())    { toast.error('Enter a title for the evaluation.'); return; }
    if (!wizardAreaCode)     { toast.error('Choose an evaluation area first.'); return; }
    try {
      const id = await createInspection({
        moduleCode:      wizardAreaCode,
        title:           newTitle.trim(),
        directorateCode: user.directorateCode,
        targetId:        wizardTargetId || undefined,
      });
      resetWizard();
      await load(activeModule);
      setSelectedId(id);
      toast.success('Evaluation started.');
    } catch (e) {
      toast.error(e instanceof Error ? e.message : 'Could not start evaluation.');
    }
  }

  if (isSuperAdmin) {
    const submittedCount = inspections.filter((inspection) =>
      ['submitted', 'under_review', 'approved', 'rejected', 'correction_required', 'completed'].includes(inspection.status)
    ).length;
    const pendingCount = inspections.filter((inspection) =>
      ['submitted', 'under_review'].includes(inspection.status)
    ).length;
    const areaCount = modules.length;

    return (
      <div className="space-y-6">
        <PageHeader title="Evaluations" subtitle="Question setup and submitted evaluation review" />

        {loading ? (
          <div className="flex h-64 items-center justify-center rounded-xl border border-slate-800/60 bg-slate-950/40">
            <ClipboardCheck className="h-8 w-8 animate-pulse text-sky-400/40" />
          </div>
        ) : (
          <div className="grid gap-4 lg:grid-cols-2">
            <NavLink
              to="/inspections/questions"
              className="group rounded-xl border border-slate-800/60 bg-slate-950/70 p-5 transition hover:border-sky-500/35 hover:bg-slate-950"
            >
              <div className="flex items-start justify-between gap-4">
                <div className="flex min-w-0 items-start gap-3">
                  <div className="flex h-10 w-10 shrink-0 items-center justify-center rounded-lg border border-sky-500/25 bg-sky-500/10">
                    <FileQuestion className="h-5 w-5 text-sky-300" />
                  </div>
                  <div className="min-w-0">
                    <p className="text-sm font-bold text-white">Questions</p>
                    <p className="mt-1 text-sm leading-6 text-slate-400">
                      Set and update evaluation questions per evaluation area. Grant yourself editing access before making changes.
                    </p>
                  </div>
                </div>
                <ArrowRight className="h-4 w-4 shrink-0 text-slate-600 transition group-hover:text-sky-300" />
              </div>
              <div className="mt-5 grid grid-cols-2 gap-3 border-t border-slate-800/50 pt-4">
                <div>
                  <p className="text-[10px] font-black uppercase tracking-widest text-slate-600">Evaluation Areas</p>
                  <p className="mt-1 text-2xl font-black tabular-nums text-white">{areaCount}</p>
                </div>
              </div>
            </NavLink>

            <NavLink
              to="/inspections/reviews"
              className="group rounded-xl border border-slate-800/60 bg-slate-950/70 p-5 transition hover:border-emerald-500/35 hover:bg-slate-950"
            >
              <div className="flex items-start justify-between gap-4">
                <div className="flex min-w-0 items-start gap-3">
                  <div className="flex h-10 w-10 shrink-0 items-center justify-center rounded-lg border border-emerald-500/25 bg-emerald-500/10">
                    <ShieldCheck className="h-5 w-5 text-emerald-300" />
                  </div>
                  <div className="min-w-0">
                    <p className="text-sm font-bold text-white">Reviewing</p>
                    <p className="mt-1 text-sm leading-6 text-slate-400">
                      Review submitted evaluations, approve clean work, decline invalid submissions, or request guided corrections.
                    </p>
                  </div>
                </div>
                <ArrowRight className="h-4 w-4 shrink-0 text-slate-600 transition group-hover:text-emerald-300" />
              </div>
              <div className="mt-5 grid grid-cols-2 gap-3 border-t border-slate-800/50 pt-4">
                <div>
                  <p className="text-[10px] font-black uppercase tracking-widest text-slate-600">Submitted</p>
                  <p className="mt-1 text-2xl font-black tabular-nums text-white">{submittedCount}</p>
                </div>
                <div>
                  <p className="text-[10px] font-black uppercase tracking-widest text-slate-600">Pending</p>
                  <p className="mt-1 text-2xl font-black tabular-nums text-amber-300">{pendingCount}</p>
                </div>
              </div>
            </NavLink>
          </div>
        )}
      </div>
    );
  }

  return (
    <div className="space-y-6">
      <PageHeader title="Evaluations" subtitle="Start, track and complete departmental evaluations" />

      {loading ? (
        <div className="flex h-64 items-center justify-center rounded-xl border border-slate-800/60 bg-slate-950/40">
          <ClipboardCheck className="h-8 w-8 animate-pulse text-sky-400/40" />
        </div>
      ) : (
        <div className="grid gap-5 lg:grid-cols-12">
          {/* Left: filters + list */}
          <div className="lg:col-span-4 space-y-4">
            <div className="rounded-xl border border-slate-800/60 bg-slate-950/70 p-4 space-y-4">
              <div>
                <p className="mb-2 text-xs font-semibold uppercase tracking-wide text-slate-500">Evaluation Area</p>
                <div className="grid grid-cols-2 gap-1.5">
                  <button
                    type="button"
                    onClick={() => setActiveModule('')}
                    className={`rounded-lg px-2.5 py-2 text-xs font-semibold transition ${
                      activeModule === ''
                        ? 'bg-sky-500/15 text-sky-300 border border-sky-500/30'
                        : 'border border-transparent bg-slate-900/40 text-slate-400 hover:text-slate-200'
                    }`}
                  >
                    All Areas
                  </button>
                  {modules.map((mod) => (
                    <button
                      key={mod.moduleCode} type="button"
                      onClick={() => setActiveModule(mod.moduleCode)}
                      title={mod.title}
                      className={`truncate rounded-lg px-2.5 py-2 text-xs font-semibold transition ${
                        activeModule === mod.moduleCode
                          ? 'bg-sky-500/15 text-sky-300 border border-sky-500/30'
                          : 'border border-transparent bg-slate-900/40 text-slate-400 hover:text-slate-200'
                      }`}
                    >
                      {mod.title}
                    </button>
                  ))}
                </div>
              </div>

              <div className="border-t border-slate-800/40 pt-4">
                <div className="mb-2 flex items-center justify-between">
                  <p className="text-xs font-semibold uppercase tracking-wide text-slate-500">Start New Evaluation</p>
                  {wizardOpen && (
                    <button
                      type="button"
                      onClick={resetWizard}
                      className="text-[10px] font-bold uppercase tracking-wide text-slate-500 hover:text-slate-300"
                    >
                      Cancel
                    </button>
                  )}
                </div>

                {!wizardOpen ? (
                  <button
                    type="button"
                    onClick={() => setWizardOpen(true)}
                    className="flex w-full items-center justify-center gap-1.5 rounded-lg border border-sky-500/20 bg-sky-500/10 px-3 py-2.5 text-sm font-semibold text-sky-300 transition hover:bg-sky-500/15"
                  >
                    <Plus className="h-4 w-4" />
                    New Evaluation
                  </button>
                ) : !wizardCategory ? (
                  // Step 1: Category
                  <div className="space-y-1.5">
                    <p className="mb-1 text-[11px] text-slate-500">Step 1 — Select department / establishment / operation category</p>
                    {TARGET_CATEGORIES.map((cat) => (
                      <button
                        key={cat.value} type="button"
                        onClick={() => setWizardCategory(cat.value)}
                        className="flex w-full items-center justify-between rounded-lg border border-slate-800/80 bg-slate-900/60 px-3 py-2.5 text-left text-sm font-semibold text-white transition hover:border-sky-500/40"
                      >
                        <span className="flex items-center gap-2"><Building2 className="h-4 w-4 text-slate-500" /> {cat.label}</span>
                        <ArrowRight className="h-3.5 w-3.5 text-slate-600" />
                      </button>
                    ))}
                  </div>
                ) : !wizardTargetId ? (
                  // Step 2: Target within category
                  <div className="space-y-2">
                    <button
                      type="button"
                      onClick={() => setWizardCategory('')}
                      className="mb-1 flex items-center gap-1 text-[11px] font-semibold text-slate-500 hover:text-slate-300"
                    >
                      <ArrowLeft className="h-3 w-3" /> {TARGET_CATEGORIES.find((c) => c.value === wizardCategory)?.label}
                    </button>
                    <p className="text-[11px] text-slate-500">Step 2 — Select target</p>
                    <div className="grid max-h-64 grid-cols-2 gap-1.5 overflow-y-auto pr-1">
                      {(targetsByCategory[wizardCategory] ?? []).map((t) => (
                        <button
                          key={t.id} type="button"
                          onClick={() => setWizardTargetId(t.id)}
                          title={t.name}
                          className="truncate rounded-lg border border-slate-800/80 bg-slate-900/60 px-2.5 py-2 text-left text-xs font-semibold text-white transition hover:border-sky-500/40"
                        >
                          {t.name}
                        </button>
                      ))}
                    </div>
                  </div>
                ) : !wizardAreaCode ? (
                  // Step 3: Evaluation Area
                  <div className="space-y-2">
                    <button
                      type="button"
                      onClick={() => setWizardTargetId('')}
                      className="mb-1 flex items-center gap-1 text-[11px] font-semibold text-slate-500 hover:text-slate-300"
                    >
                      <ArrowLeft className="h-3 w-3" /> {wizardTarget?.name}
                    </button>
                    <p className="text-[11px] text-slate-500">Step 3 — Select evaluation area</p>
                    <div className="grid max-h-64 grid-cols-1 gap-1.5 overflow-y-auto pr-1">
                      {evaluationAreas.map((area) => (
                        <button
                          key={area.moduleCode} type="button"
                          onClick={() => setWizardAreaCode(area.moduleCode)}
                          className="w-full truncate rounded-lg border border-slate-800/80 bg-slate-900/60 px-3 py-2 text-left text-xs font-semibold text-white transition hover:border-sky-500/40"
                        >
                          {area.title}
                        </button>
                      ))}
                    </div>
                  </div>
                ) : (
                  // Step 4: Title + start
                  <div className="space-y-2">
                    <button
                      type="button"
                      onClick={() => setWizardAreaCode('')}
                      className="mb-1 flex items-center gap-1 text-[11px] font-semibold text-slate-500 hover:text-slate-300"
                    >
                      <ArrowLeft className="h-3 w-3" /> {wizardArea?.title}
                    </button>
                    <p className="text-[11px] text-slate-500">
                      {wizardTarget?.name} · {wizardArea?.title}
                    </p>
                    <div className="flex gap-2">
                      <input
                        className="flex-1 min-w-0 rounded-lg border border-slate-800/80 bg-slate-900/60 px-3 py-2 text-sm text-white placeholder:text-slate-600 outline-none focus:border-sky-500/40"
                        placeholder={`e.g. ${wizardArea?.title} — Q3 review`}
                        value={newTitle}
                        onChange={(e) => setNewTitle(e.target.value)}
                        onKeyDown={(e) => { if (e.key === 'Enter') void handleCreate(); }}
                        autoFocus
                      />
                      <button
                        type="button" onClick={() => void handleCreate()}
                        className="flex shrink-0 items-center gap-1.5 rounded-lg border border-sky-500/20 bg-sky-500/10 px-3 text-sm font-semibold text-sky-300 transition hover:bg-sky-500/15"
                      >
                        <Plus className="h-4 w-4" />
                      </button>
                    </div>
                  </div>
                )}
              </div>

              <div className="border-t border-slate-800/40 pt-4 space-y-2 max-h-[440px] overflow-y-auto pr-0.5">
                <div className="flex items-center justify-between mb-1">
                  <p className="text-xs font-semibold uppercase tracking-wide text-slate-500 flex items-center gap-1.5">
                    <Layers3 className="h-3.5 w-3.5" /> Evaluations
                  </p>
                  <span className="text-xs text-slate-600">{inspections.length}</span>
                </div>

                {inspections.length === 0 ? (
                  <p className="py-6 text-center text-sm text-slate-600">No evaluations yet — start one above.</p>
                ) : (
                  inspections.map((ins) => {
                    const isActive = selectedId === ins._id;
                    return (
                      <button
                        key={ins._id} type="button"
                        onClick={() => setSelectedId(ins._id)}
                        className={`w-full rounded-lg border p-3.5 text-left transition-all ${
                          isActive ? 'border-sky-500/40 bg-sky-950/60' : 'border-slate-800/60 bg-slate-900/20 hover:border-slate-700/60'
                        }`}
                      >
                        <div className="flex items-center justify-between gap-2">
                          {!activeModule && (
                            <span className="truncate text-[11px] font-medium text-slate-500">
                              {moduleTitleByCode[ins.moduleCode] ?? ins.moduleCode}
                            </span>
                          )}
                          <span className={`ml-auto shrink-0 rounded-full border px-2 py-0.5 text-[10px] font-semibold ${statusColor(ins.status)}`}>
                            {statusLabel(ins.status)}
                          </span>
                        </div>
                        <p className="mt-1.5 text-sm font-semibold text-white line-clamp-1">{ins.title}</p>
                        {ins.targetName && (
                          <p className="mt-0.5 truncate text-[11px] text-slate-500">{ins.targetName}</p>
                        )}
                        <div className="mt-2 flex items-center justify-between text-xs text-slate-500 border-t border-slate-800/40 pt-2">
                          <span className={`font-semibold ${scoreColor(ins.scoreOverall)}`}>{ins.scoreOverall}% score</span>
                          <span>{timeAgo(ins.updatedAt)}</span>
                        </div>
                      </button>
                    );
                  })
                )}
              </div>
            </div>
          </div>

          {/* Right: assessment panel */}
          <div className="lg:col-span-8">
            {detail ? (
              <TacticalAssessment
                detail={detail}
                onChange={async () => {
                  const refreshed = await getInspectionDetail(detail.inspection._id);
                  setDetail(refreshed as InspectionDetail);
                  await load(activeModule);
                }}
              />
            ) : (
              <div className="flex h-[520px] flex-col items-center justify-center rounded-xl border border-dashed border-slate-800/60 bg-slate-950/40 text-center gap-3">
                <Fingerprint className="h-12 w-12 text-sky-500/20" />
                <div>
                  <p className="text-sm font-semibold text-slate-400">Select an evaluation</p>
                  <p className="mt-1 text-sm text-slate-600">Choose one from the list, or start a new one above.</p>
                </div>
              </div>
            )}
          </div>
        </div>
      )}
    </div>
  );
}
