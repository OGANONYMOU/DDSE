import { useState, useEffect, useCallback } from 'react';
import { X, History, UploadCloud, FileText, CheckCircle, ArrowRight } from 'lucide-react';
import { toast } from 'sonner';
import { useAuth } from '../../context/AuthContext';
import { uploadProjectDocumentRevision, getProjectDocumentHistory } from '../../services/projects';
import type { ProjectDocument } from '../../types/projects';

const ALLOWED_TYPES = [
  'application/pdf',
  'application/msword',
  'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'image/jpeg',
  'image/png',
  'image/webp',
];

interface Props {
  document: ProjectDocument;
  onClose:  () => void;
  onUploaded?: () => void;
}

export default function DocumentRevisionModal({ document: initialDoc, onClose, onUploaded }: Props) {
  const { user } = useAuth();
  const [history, setHistory] = useState<ProjectDocument[]>([initialDoc]);
  const [loading, setLoading] = useState(true);
  const [file, setFile]       = useState<File | null>(null);
  const [fileError, setFileError] = useState<string | null>(null);
  const [submitting, setSubmitting] = useState(false);
  const [notes, setNotes]     = useState('');

  const loadHistory = useCallback(async () => {
    setLoading(true);
    try {
      const list = await getProjectDocumentHistory(initialDoc.projectId, initialDoc.id);
      setHistory(list.length > 0 ? list : [initialDoc]);
    } catch {
      setHistory([initialDoc]);
    } finally {
      setLoading(false);
    }
  }, [initialDoc]);

  useEffect(() => {
    loadHistory();
  }, [loadHistory]);

  function handleFileChange(f: File | null) {
    if (f && !ALLOWED_TYPES.includes(f.type)) {
      setFileError('Only PDF, Word (.doc/.docx), or Image (.jpg/.png/.webp) files are accepted.');
      setFile(null);
      return;
    }
    setFileError(null);
    setFile(f);
  }

  async function handleUploadRevision() {
    if (!file) {
      toast.error('Select a new revision file to upload.');
      return;
    }

    setSubmitting(true);
    try {
      const latestDoc = history[0] ?? initialDoc;
      await uploadProjectDocumentRevision({
        projectId: latestDoc.projectId,
        supersedesId: latestDoc.id,
        file,
        title: latestDoc.title,
        docType: latestDoc.docType,
        uploaderId: user.id,
        notes: notes.trim() || undefined,
      });

      toast.success(`Revision ${(latestDoc.revision || 1) + 1} uploaded successfully.`);
      setFile(null);
      setNotes('');
      await loadHistory();
      if (onUploaded) onUploaded();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Could not upload document revision.');
    } finally {
      setSubmitting(false);
    }
  }

  const latestDoc = history[0] ?? initialDoc;

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/80 backdrop-blur-sm px-4">
      <div className="w-full max-w-xl max-h-[90vh] overflow-y-auto rounded-2xl border border-slate-800 bg-slate-950 p-6 shadow-2xl">
        <div className="flex items-center justify-between mb-5">
          <div className="flex items-center gap-3">
            <div className="flex h-10 w-10 items-center justify-center rounded-xl border border-sky-500/30 bg-sky-500/10">
              <History className="h-5 w-5 text-sky-400" />
            </div>
            <div>
              <p className="text-base font-bold text-white">Document Revision History</p>
              <p className="text-xs text-slate-400">{initialDoc.title} ({initialDoc.docType})</p>
            </div>
          </div>
          <button type="button" onClick={onClose} className="text-slate-500 hover:text-slate-300 transition">
            <X className="h-5 w-5" />
          </button>
        </div>

        {/* Upload New Revision Section */}
        <div className="mb-6 rounded-xl border border-slate-800 bg-slate-900/60 p-4 space-y-3">
          <p className="text-xs font-semibold uppercase tracking-wider text-sky-400">Upload New Revision</p>
          <p className="text-xs text-slate-400">
            Current active version: <strong className="text-white">Revision {latestDoc.revision}</strong>. Uploading a new file preserves all historical revisions in the audit log.
          </p>

          <div>
            <label className="flex cursor-pointer items-center gap-3 rounded-lg border border-dashed border-slate-700 bg-slate-900/40 px-3 py-2.5 text-xs text-slate-400 transition hover:border-sky-500/40 hover:text-slate-300">
              {file ? <FileText className="h-4 w-4 shrink-0 text-sky-400" /> : <UploadCloud className="h-4 w-4 shrink-0" />}
              <span className="truncate">{file ? file.name : 'Select file for Revision ' + ((latestDoc.revision || 1) + 1)}</span>
              <input
                type="file"
                accept=".pdf,.doc,.docx,.jpg,.jpeg,.png,.webp,application/pdf,application/msword,application/vnd.openxmlformats-officedocument.wordprocessingml.document,image/jpeg,image/png,image/webp"
                className="hidden"
                onChange={(e) => handleFileChange(e.target.files?.[0] ?? null)}
              />
            </label>
            {fileError && <p className="mt-1 text-xs text-rose-400">{fileError}</p>}
          </div>

          <div>
            <input
              type="text"
              className="w-full rounded-lg border border-slate-800 bg-slate-900 px-3 py-1.5 text-xs text-white placeholder:text-slate-600 outline-none focus:border-sky-500/40"
              placeholder="Revision notes (optional)..."
              value={notes}
              onChange={(e) => setNotes(e.target.value)}
            />
          </div>

          <div className="flex justify-end">
            <button
              type="button"
              onClick={handleUploadRevision}
              disabled={!file || submitting}
              className="rounded-lg border border-sky-500/40 bg-sky-500/20 px-3.5 py-1.5 text-xs font-semibold text-sky-300 transition hover:bg-sky-500/30 disabled:opacity-50"
            >
              {submitting ? 'Uploading…' : `Upload Revision ${(latestDoc.revision || 1) + 1}`}
            </button>
          </div>
        </div>

        {/* Version History List */}
        <div className="space-y-3">
          <p className="text-xs font-semibold uppercase tracking-wider text-slate-400">Revision Chain ({history.length})</p>

          {loading ? (
            <p className="py-4 text-center text-xs text-slate-500">Loading version history…</p>
          ) : (
            <div className="space-y-2">
              {history.map((doc, idx) => (
                <div
                  key={doc.id}
                  className={`flex items-center justify-between rounded-xl border p-3 ${
                    idx === 0
                      ? 'border-sky-500/40 bg-sky-500/5 text-white'
                      : 'border-slate-800 bg-slate-900/40 text-slate-400'
                  }`}
                >
                  <div className="flex items-center gap-3">
                    <div className="flex h-8 w-8 items-center justify-center rounded-lg bg-slate-800 text-xs font-bold text-sky-400">
                      R{doc.revision}
                    </div>
                    <div>
                      <div className="flex items-center gap-2">
                        <p className="text-xs font-semibold text-white">{doc.fileName || doc.title}</p>
                        {idx === 0 && (
                          <span className="inline-flex items-center gap-1 rounded bg-sky-500/20 px-1.5 py-0.5 text-[10px] font-medium text-sky-300">
                            <CheckCircle className="h-3 w-3" /> Current
                          </span>
                        )}
                      </div>
                      <p className="text-[10px] text-slate-500">
                        Uploaded by {doc.uploadedByName || 'User'} on {new Date(doc.createdAt).toLocaleDateString()}
                      </p>
                    </div>
                  </div>

                  <a
                    href={doc.filePath}
                    target="_blank"
                    rel="noreferrer"
                    className="flex items-center gap-1 text-xs text-sky-400 hover:text-sky-300 transition"
                  >
                    View <ArrowRight className="h-3 w-3" />
                  </a>
                </div>
              ))}
            </div>
          )}
        </div>

        <div className="mt-6 flex justify-end pt-4 border-t border-slate-800">
          <button
            type="button"
            onClick={onClose}
            className="rounded-lg border border-slate-800 px-4 py-2 text-xs font-semibold text-slate-400 transition hover:bg-slate-900 hover:text-slate-200"
          >
            Close
          </button>
        </div>
      </div>
    </div>
  );
}
