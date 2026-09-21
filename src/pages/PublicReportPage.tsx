import { useEffect, useState } from 'react';
import { useParams, Link } from 'react-router-dom';
import { ShieldCheck, Download, Printer, AlertTriangle, Building2, CheckCircle2 } from 'lucide-react';

interface PublicReportData {
  title: string;
  summary: string;
  content: string;
  classification: string;
  publishedAt: string;
}

export default function PublicReportPage() {
  const { slug } = useParams<{ slug: string }>();
  const [report, setReport]   = useState<PublicReportData | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError]     = useState<string | null>(null);

  useEffect(() => {
    if (!slug) {
      setError('Invalid report link.');
      setLoading(false);
      return;
    }

    let cancelled = false;
    async function fetchPublicReport() {
      try {
        const supabaseUrl = import.meta.env.VITE_SUPABASE_URL || '';
        const anonKey = import.meta.env.VITE_SUPABASE_ANON_KEY || '';
        const res = await fetch(`${supabaseUrl}/functions/v1/get-public-report?slug=${encodeURIComponent(slug!)}`, {
          headers: {
            apikey: anonKey,
          },
        });

        const data = await res.json();
        if (!res.ok || !data.success) {
          throw new Error(data.error || 'Failed to load public report.');
        }

        if (!cancelled) {
          setReport(data.report);
        }
      } catch (err) {
        if (!cancelled) {
          setError(err instanceof Error ? err.message : 'Report not available.');
        }
      } finally {
        if (!cancelled) setLoading(false);
      }
    }

    fetchPublicReport();
    return () => { cancelled = true; };
  }, [slug]);

  function handlePrint() {
    window.print();
  }

  if (loading) {
    return (
      <div className="min-h-screen flex items-center justify-center bg-slate-950 text-white p-6">
        <div className="flex flex-col items-center gap-3">
          <div className="h-8 w-8 animate-spin rounded-full border-2 border-sky-400 border-t-transparent" />
          <p className="text-sm font-medium text-slate-400">Loading DHQ Official Report…</p>
        </div>
      </div>
    );
  }

  if (error || !report) {
    return (
      <div className="min-h-screen flex items-center justify-center bg-slate-950 text-white p-6">
        <div className="w-full max-w-md rounded-2xl border border-slate-800 bg-slate-900/60 p-6 text-center shadow-2xl">
          <AlertTriangle className="mx-auto h-12 w-12 text-amber-400 mb-3" />
          <h2 className="text-lg font-bold text-white">Report Unavailable</h2>
          <p className="mt-2 text-xs text-slate-400">{error || 'This report publication link is invalid or expired.'}</p>
          <div className="mt-6">
            <Link
              to="/"
              className="inline-flex items-center gap-2 rounded-lg border border-slate-700 bg-slate-800 px-4 py-2 text-xs font-semibold text-slate-200 transition hover:bg-slate-700"
            >
              Return Home
            </Link>
          </div>
        </div>
      </div>
    );
  }

  return (
    <div className="min-h-screen bg-slate-950 text-slate-100 p-4 sm:p-8 font-sans">
      <div className="mx-auto max-w-3xl space-y-6">
        {/* Header Bar */}
        <header className="flex items-center justify-between rounded-2xl border border-slate-800 bg-slate-900/60 p-4 sm:p-6 backdrop-blur-md shadow-xl">
          <div className="flex items-center gap-3">
            <div className="flex h-12 w-12 items-center justify-center rounded-xl border border-sky-500/30 bg-sky-500/10">
              <ShieldCheck className="h-6 w-6 text-sky-400" />
            </div>
            <div>
              <div className="flex items-center gap-2">
                <p className="text-sm font-bold text-white tracking-wide">DEFENCE HEADQUARTERS</p>
                <span className="inline-flex items-center gap-1 rounded bg-emerald-500/20 px-2 py-0.5 text-[10px] font-semibold text-emerald-400">
                  <CheckCircle2 className="h-3 w-3" /> VERIFIED OFFICIAL
                </span>
              </div>
              <p className="text-xs text-slate-400">Directorate of Defence State Directorate (DDSE)</p>
            </div>
          </div>

          <div className="flex items-center gap-2 print:hidden">
            <button
              type="button"
              onClick={handlePrint}
              className="inline-flex items-center gap-1.5 rounded-lg border border-slate-700 bg-slate-800 px-3 py-1.5 text-xs font-medium text-slate-200 transition hover:bg-slate-700"
            >
              <Printer className="h-3.5 w-3.5" /> Print / Save PDF
            </button>
          </div>
        </header>

        {/* Main Document Body */}
        <main className="rounded-2xl border border-slate-800 bg-slate-900/40 p-6 sm:p-10 shadow-2xl space-y-6">
          <div className="border-b border-slate-800 pb-4">
            <div className="flex items-center justify-between mb-2">
              <span className="inline-block rounded border border-emerald-500/30 bg-emerald-500/10 px-2.5 py-1 text-[11px] font-bold tracking-wider text-emerald-400">
                CLASSIFICATION: {report.classification}
              </span>
              <p className="text-xs text-slate-500">
                Published: {new Date(report.publishedAt).toLocaleDateString(undefined, { year: 'numeric', month: 'long', day: 'numeric' })}
              </p>
            </div>
            <h1 className="text-xl sm:text-2xl font-extrabold text-white leading-tight">{report.title}</h1>
          </div>

          {report.summary && (
            <div className="rounded-xl border border-sky-500/20 bg-sky-500/5 p-4 text-xs text-sky-200 leading-relaxed">
              <strong className="block font-semibold text-sky-400 mb-1">Executive Summary:</strong>
              {report.summary}
            </div>
          )}

          <div className="prose prose-invert max-w-none text-xs sm:text-sm text-slate-300 leading-relaxed space-y-4">
            {report.content ? (
              <div dangerouslySetInnerHTML={{ __html: report.content }} />
            ) : (
              <p className="italic text-slate-500">No additional body content provided for this public report release.</p>
            )}
          </div>

          <div className="border-t border-slate-800 pt-6 text-[11px] text-slate-500 flex flex-col sm:flex-row items-center justify-between gap-2">
            <p>© {new Date().getFullYear()} Defence Headquarters — Republic of Nigeria.</p>
            <p className="font-mono">Verification Ref: {slug}</p>
          </div>
        </main>
      </div>
    </div>
  );
}
