import { createClient, type Session, type User } from '@supabase/supabase-js';
import type { PlatformUser } from '../types/platform';

const supabaseUrl = import.meta.env.VITE_SUPABASE_URL as string | undefined;
const supabaseAnonKey = import.meta.env.VITE_SUPABASE_ANON_KEY as string | undefined;

export const supabaseMisconfigured = !supabaseUrl || !supabaseAnonKey;

export const supabase = createClient(
  supabaseUrl ?? 'https://placeholder.supabase.co',
  supabaseAnonKey ?? 'placeholder',
  {
    auth: {
      persistSession: true,
      detectSessionInUrl: false,
    },
  }
);

// `.local` is an RFC 6761 special-use TLD that Supabase Auth's live hosted
// project rejects outright with `email_address_invalid` (confirmed against
// the deployed project — no account, self-registered or admin-created,
// could ever be created while this used `.local`). `.internal.ddse.app`
// isn't a reserved TLD, so it passes format validation; it's never actually
// used for mail delivery (email confirmations aren't relied on for this
// alias scheme), so it doesn't need to resolve.
export function serviceNumberToEmail(serviceNumber: string) {
  return `${serviceNumber.trim().toLowerCase()}@internal.ddse.app`;
}

export async function toPlatformUser(user: User | null): Promise<PlatformUser | null> {
  if (!user) return null;

  // SECURITY FIX: Always fetch authoritative user data from user_profiles table
  // instead of relying on user metadata which can be manipulated
  const { data: profile, error } = await supabase
    .from('user_profiles')
    .select('id, full_name, email, service_number, rank_code, role_code, directorate_code, status, mfa_required, mfa_enrolled, must_change_password, is_platform_owner')
    .eq('id', user.id)
    .single();

  if (error || !profile) {
    // Fallback to metadata only if profile doesn't exist yet (e.g., during initial registration)
    const meta = (user.user_metadata ?? {}) as Record<string, unknown>;
    return {
      id:                 user.id,
      fullName:           String(meta.fullName          ?? meta.full_name ?? ''),
      email:              String(meta.email             ?? ''),
      serviceNumber:      String(meta.serviceNumber     ?? user.email?.split('@')[0] ?? ''),
      rankCode:           String(meta.rankCode          ?? ''),
      roleCode:           String(meta.roleCode          ?? 'staff'),
      directorateCode:    String(meta.directorateCode   ?? meta.directorate ?? ''),
      status:             String(meta.status            ?? 'active'),
      mfaRequired:        Boolean(meta.mfaRequired      ?? false),
      mfaEnrolled:        Boolean(meta.mfaEnrolled      ?? false),
      mustChangePassword: Boolean(meta.mustChangePassword ?? false),
      isPlatformOwner:    Boolean(meta.isPlatformOwner  ?? false),
    };
  }

  return {
    id:                 profile.id,
    fullName:           profile.full_name,
    email:              profile.email,
    serviceNumber:      profile.service_number,
    rankCode:           profile.rank_code,
    roleCode:           profile.role_code,
    directorateCode:    profile.directorate_code,
    status:             profile.status,
    mfaRequired:        profile.mfa_required,
    mfaEnrolled:        profile.mfa_enrolled,
    mustChangePassword: profile.must_change_password,
    isPlatformOwner:    profile.is_platform_owner,
  };
}

export function sessionExpiresAt(session: Session | null | undefined) {
  if (!session?.expires_at) return Date.now() + 60 * 60 * 1000;
  return session.expires_at * 1000;
}
