// DDSE Command Broadcast Service
// Manages command-wide operational broadcasts to specific roles/directorates.
// Broadcasts are one-directional: command → field personnel.

import { supabase } from '../lib/supabase';
import type { RoleCode } from '../lib/rbac';

// ─── Types ────────────────────────────────────────────────────────────────────

export type BroadcastPriority       = 'URGENT' | 'NORMAL' | 'ROUTINE';
export type BroadcastClassification = 'UNCLASSIFIED' | 'RESTRICTED' | 'CONFIDENTIAL';
export type BroadcastStatus         = 'active' | 'expired' | 'recalled';

export interface CommandBroadcast {
  id:               string;
  subject:          string;
  body:             string;
  priority:         BroadcastPriority;
  classification:   BroadcastClassification;
  targetRoles:      RoleCode[];
  targetDirectorates?: string[];
  authorId?:        string;
  authorName:       string;
  authorRole:       string;
  status:           BroadcastStatus;
  publishedAt:      number;
  expiresAt?:       number;
  readCount:        number;
  totalRecipients?: number;
  // I-11: Acknowledgement enforcement
  requiresAck:      boolean;
  ackDeadlineAt?:   number;
}

export interface BroadcastDraft {
  subject:          string;
  body:             string;
  priority:         BroadcastPriority;
  classification:   BroadcastClassification;
  targetRoles:      RoleCode[];
  targetDirectorates?: string[];
  expiresInHours?:  number;
}

// ─── Constants ────────────────────────────────────────────────────────────────

export const PRIORITY_CONFIG: Record<BroadcastPriority, {
  label: string;
  color: string;
  dot:   string;
  badge: string;
}> = {
  URGENT: {
    label: 'URGENT',
    color: 'text-rose-400',
    dot:   'bg-rose-500 animate-pulse',
    badge: 'border-rose-500/30 bg-rose-500/10 text-rose-300',
  },
  NORMAL: {
    label: 'NORMAL',
    color: 'text-amber-400',
    dot:   'bg-amber-500',
    badge: 'border-amber-500/30 bg-amber-500/10 text-amber-300',
  },
  ROUTINE: {
    label: 'ROUTINE',
    color: 'text-slate-400',
    dot:   'bg-slate-600',
    badge: 'border-slate-700/50 bg-slate-800/20 text-slate-400',
  },
};

export const CLASSIFICATION_CONFIG: Record<BroadcastClassification, {
  color: string;
  badge: string;
}> = {
  UNCLASSIFIED: { color: 'text-slate-400',  badge: 'border-slate-700/40  bg-slate-800/20  text-slate-400' },
  RESTRICTED:   { color: 'text-amber-400',  badge: 'border-amber-500/30  bg-amber-500/10  text-amber-300' },
  CONFIDENTIAL: { color: 'text-rose-400',   badge: 'border-rose-500/30   bg-rose-500/10   text-rose-300'  },
};

// ─── Service ──────────────────────────────────────────────────────────────────

export async function getBroadcasts(opts: {
  status?:   BroadcastStatus;
  priority?: BroadcastPriority;
  limit?:    number;
} = {}): Promise<CommandBroadcast[]> {
  const limit = opts.limit ?? 20;

  let query = supabase
    .from('broadcasts')
    .select('*')
    .order('published_at', { ascending: false })
    .limit(limit);

  if (opts.status)   query = query.eq('status', opts.status);
  if (opts.priority) query = query.eq('priority', opts.priority);

  const { data, error } = await query;
  if (error) throw error;

  return (data ?? []).map((r) => ({
    id:             r.id,
    subject:        r.subject,
    body:           r.body,
    priority:       r.priority as BroadcastPriority,
    classification: r.classification as BroadcastClassification,
    targetRoles:    r.target_roles ?? [],
    authorName:     r.author_name,
    authorRole:     r.author_role,
    status:         r.status as BroadcastStatus,
    publishedAt:    new Date(r.published_at).getTime(),
    expiresAt:      r.expires_at ? new Date(r.expires_at).getTime() : undefined,
    readCount:      r.read_count ?? 0,
    // I-11: acknowledgement fields
    requiresAck:    Boolean(r.requires_ack ?? false),
    ackDeadlineAt:  r.ack_deadline_at ? new Date(r.ack_deadline_at).getTime() : undefined,
  }));
}

export async function publishBroadcast(
  draft: BroadcastDraft,
  author: { name: string; role: string; id?: string }
): Promise<CommandBroadcast> {
  const broadcast: CommandBroadcast = {
    id:             `bc-${Date.now()}`,
    subject:        draft.subject,
    body:           draft.body,
    priority:       draft.priority,
    classification: draft.classification,
    targetRoles:    draft.targetRoles,
    targetDirectorates: draft.targetDirectorates,
    authorId:       author.id,
    authorName:     author.name,
    authorRole:     author.role,
    status:         'active',
    publishedAt:    Date.now(),
    expiresAt:      draft.expiresInHours
      ? Date.now() + draft.expiresInHours * 60 * 60 * 1000
      : undefined,
    readCount:      0,
    // I-11: URGENT and CRITICAL broadcasts require acknowledgement
    requiresAck:    draft.priority === 'URGENT',
    ackDeadlineAt:  draft.priority === 'URGENT' && draft.expiresInHours
      ? Date.now() + Math.min(draft.expiresInHours, 4) * 60 * 60 * 1000
      : undefined,
  };

  const { data, error } = await supabase.from('broadcasts').insert({
    subject:        broadcast.subject,
    body:           broadcast.body,
    priority:       broadcast.priority,
    classification: broadcast.classification,
    target_roles:   broadcast.targetRoles,
    author_id:      broadcast.authorId ?? null,
    author_name:    broadcast.authorName,
    author_role:    broadcast.authorRole,
    status:         'active',
    published_at:   new Date(broadcast.publishedAt).toISOString(),
    expires_at:     broadcast.expiresAt ? new Date(broadcast.expiresAt).toISOString() : null,
    requires_ack:   broadcast.requiresAck,
    ack_deadline_at: broadcast.ackDeadlineAt ? new Date(broadcast.ackDeadlineAt).toISOString() : null,
  }).select().single();

  if (error) throw error;
  broadcast.id = data.id;

  // Fan out notifications to recipients via edge function (service-role
  // required server-side). The broadcast itself is already persisted at
  // this point, so a fan-out failure here is logged but not fatal to the
  // publish — recipients just won't get a notification for this one.
  try {
    const { data: sessionData } = await supabase.auth.getSession();
    const token = sessionData?.session?.access_token;
    const SUPABASE_URL = import.meta.env.VITE_SUPABASE_URL;
    if (token && SUPABASE_URL) {
      const res = await fetch(`${SUPABASE_URL}/functions/v1/publish-broadcast`, {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${token}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          broadcastId: broadcast.id,
          subject: broadcast.subject,
          body: broadcast.body,
          priority: broadcast.priority,
          targetRoles: broadcast.targetRoles,
        }),
      });
      if (!res.ok) {
        console.error('publish-broadcast notification fan-out failed', await res.text().catch(() => res.statusText));
      }
    }
  } catch (err) {
    console.error('publish-broadcast notification fan-out failed', err);
  }

  return broadcast;
}

export function isExpired(broadcast: CommandBroadcast): boolean {
  return !!broadcast.expiresAt && Date.now() > broadcast.expiresAt;
}

export function readPercentage(broadcast: CommandBroadcast): number {
  if (!broadcast.totalRecipients || broadcast.totalRecipients === 0) return 0;
  return Math.round((broadcast.readCount / broadcast.totalRecipients) * 100);
}
