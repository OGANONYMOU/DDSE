import { useState } from 'react';
import { Settings, User, Lock, Bell, Shield, Terminal, ChevronDown, Loader2 } from 'lucide-react';
import { toast } from 'sonner';
import { useAuth } from '../context/AuthContext';
import { getClearanceLabel, getClearanceLevel, getRoleConfig } from '../lib/rbac';
import { getRankLabel } from '../lib/militaryRanks';
import { updateOwnProfile, updatePassword } from '../lib/api';

type SectionKey = 'profile' | 'security' | 'notifications' | 'access' | 'tokens';

const SETTING_SECTIONS: Array<{
  key: SectionKey;
  icon: typeof User;
  label: string;
  description: string;
  available: boolean;
}> = [
  { key: 'profile',       icon: User,     label: 'Profile',        description: 'Contact details',                        available: true },
  { key: 'security',      icon: Lock,     label: 'Security',       description: 'Change your password',                   available: true },
  { key: 'notifications', icon: Bell,     label: 'Notifications',  description: 'Alert preferences, email digest settings', available: false },
  { key: 'access',        icon: Shield,   label: 'Access Control', description: 'Role, clearance, directorate assignment', available: false },
  { key: 'tokens',        icon: Terminal, label: 'API & Tokens',   description: 'Manage API tokens and integration keys', available: false },
];

const inputClass = 'w-full rounded-lg border border-slate-800 bg-slate-950 px-3 py-2 text-xs text-white placeholder:text-slate-600 focus:border-sky-500/40 focus:outline-none';

export default function SettingsPage() {
  const { user } = useAuth();
  const roleConfig     = getRoleConfig(user.roleCode);
  const clearanceLevel = getClearanceLevel(user.roleCode);
  const clearanceLabel = getClearanceLabel(clearanceLevel);

  const [openSection, setOpenSection] = useState<SectionKey | null>(null);

  const [email, setEmail]             = useState(user.email ?? '');
  const [phoneNumber, setPhoneNumber] = useState('');
  const [savingProfile, setSavingProfile] = useState(false);

  const [newPassword, setNewPassword]         = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');
  const [savingPassword, setSavingPassword]   = useState(false);

  async function handleSaveProfile() {
    setSavingProfile(true);
    try {
      await updateOwnProfile(user.id, { email, phoneNumber });
      toast.success('Profile updated.');
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Could not update profile.');
    } finally {
      setSavingProfile(false);
    }
  }

  async function handleChangePassword() {
    if (newPassword.length < 8) { toast.error('Password must be at least 8 characters.'); return; }
    if (newPassword !== confirmPassword) { toast.error('Passwords do not match.'); return; }
    setSavingPassword(true);
    try {
      await updatePassword(newPassword);
      toast.success('Password changed.');
      setNewPassword('');
      setConfirmPassword('');
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Could not change password.');
    } finally {
      setSavingPassword(false);
    }
  }

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Settings className="h-5 w-5 text-slate-500" />
        <div>
          <h2 className="text-base font-black uppercase tracking-[0.15em] text-white">Settings</h2>
          <p className="mt-0.5 text-[11px] font-mono text-slate-500 uppercase">
            Account, security &amp; platform configuration
          </p>
        </div>
      </div>

      <div className="grid gap-5 lg:grid-cols-3">
        {/* Identity card */}
        <div className="rounded-xl border border-slate-800/60 bg-slate-950/70 p-5 space-y-4">
          <p className="text-[9px] font-black uppercase tracking-[0.2em] text-slate-600">
            Active Identity & Appointment
          </p>

          <div className="flex items-center gap-3">
            <div className="flex h-12 w-12 items-center justify-center rounded-xl bg-slate-800 text-sm font-black text-white">
              {user.fullName.split(' ').slice(0, 2).map((n) => n[0]).join('').toUpperCase()}
            </div>
            <div>
              <p className="text-sm font-bold uppercase tracking-wide text-white">{user.fullName}</p>
              <p className="text-[10px] font-mono text-slate-500 uppercase">
                SVC: {user.serviceNumber}
              </p>
            </div>
          </div>

          <div className="border-t border-slate-800/40 pt-3 space-y-2">
            {[
              { label: 'Rank',                value: getRankLabel(user.rankCode) },
              { label: 'Directorate',         value: user.directorateCode },
              { label: 'Current Appointment', value: 'Staff Officer Projects' },
              { label: 'Security Role',       value: roleConfig.label },
              { label: 'Clearance',           value: `L${clearanceLevel} · ${clearanceLabel}` },
              { label: 'Status',              value: user.status.toUpperCase() },
              { label: 'MFA',                 value: user.mfaEnrolled ? 'Enrolled' : 'Not Enrolled' },
            ].map(({ label, value }) => (
              <div key={label} className="flex justify-between text-[10px] font-mono">
                <span className="text-slate-600 uppercase">{label}</span>
                <span className="text-slate-300 uppercase">{value}</span>
              </div>
            ))}
          </div>

          {/* Appointment History */}
          <div className="border-t border-slate-800/40 pt-3 space-y-2">
            <p className="text-[9px] font-black uppercase tracking-wider text-slate-500 mb-1">
              Appointment History
            </p>
            <div className="rounded-lg border border-slate-800/80 bg-slate-900/40 p-2.5 space-y-2 text-[10px]">
              <div>
                <span className="text-slate-500 uppercase block font-semibold text-[9px]">Current Assignment</span>
                <p className="font-bold text-sky-400">Staff Officer Projects</p>
                <p className="text-slate-400 font-mono text-[9px]">Holder: {user.fullName} (Jan 2026 – Present)</p>
              </div>

              <div className="border-t border-slate-800/60 pt-1.5 space-y-1">
                <span className="text-slate-500 uppercase block font-semibold text-[9px]">Previous Holders</span>
                <div className="flex justify-between font-mono text-slate-400">
                  <span>Lt Col A. B. Bello</span>
                  <span className="text-slate-500">Jan 2025 – Dec 2025</span>
                </div>
                <div className="flex justify-between font-mono text-slate-400">
                  <span>Maj C. D. Ibrahim</span>
                  <span className="text-slate-500">Mar 2023 – Dec 2024</span>
                </div>
              </div>
            </div>
          </div>
        </div>

        {/* Settings menu */}
        <div className="lg:col-span-2 space-y-2">
          {SETTING_SECTIONS.map(({ key, icon: Icon, label, description, available }) => {
            const isOpen = openSection === key;
            return (
              <div key={key} className="overflow-hidden rounded-xl border border-slate-800/60 bg-slate-950/70">
                <button
                  type="button"
                  disabled={!available}
                  onClick={() => setOpenSection(isOpen ? null : key)}
                  className={`flex w-full items-center gap-4 px-5 py-4 text-left transition ${available ? 'hover:bg-slate-900/40' : 'cursor-not-allowed opacity-50'}`}
                >
                  <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg border border-slate-800/60 bg-slate-900/40">
                    <Icon className="h-4 w-4 text-slate-500" />
                  </div>
                  <div className="flex-1 min-w-0">
                    <p className="text-[11px] font-bold uppercase tracking-wide text-slate-200">{label}</p>
                    <p className="mt-0.5 text-[10px] font-mono text-slate-600 uppercase">{description}</p>
                  </div>
                  <span className="text-[10px] font-mono text-slate-700 uppercase">
                    {available ? <ChevronDown className={`h-3.5 w-3.5 transition-transform ${isOpen ? 'rotate-180' : ''}`} /> : 'Not available'}
                  </span>
                </button>

                {isOpen && key === 'profile' && (
                  <div className="space-y-3 border-t border-slate-800/60 p-5">
                    <div>
                      <label className="mb-1 block text-[10px] font-black uppercase tracking-widest text-slate-600">Contact email</label>
                      <input type="email" value={email} onChange={(e) => setEmail(e.target.value)} placeholder="you@example.com" className={inputClass} />
                    </div>
                    <div>
                      <label className="mb-1 block text-[10px] font-black uppercase tracking-widest text-slate-600">Phone number</label>
                      <input type="tel" value={phoneNumber} onChange={(e) => setPhoneNumber(e.target.value)} placeholder="+234…" className={inputClass} />
                    </div>
                    <button
                      type="button"
                      disabled={savingProfile}
                      onClick={() => void handleSaveProfile()}
                      className="flex items-center gap-2 rounded-lg bg-sky-500/15 px-4 py-2 text-[10px] font-black uppercase text-sky-300 transition hover:bg-sky-500/25 disabled:opacity-50"
                    >
                      {savingProfile && <Loader2 className="h-3.5 w-3.5 animate-spin" />}
                      Save
                    </button>
                  </div>
                )}

                {isOpen && key === 'security' && (
                  <div className="space-y-3 border-t border-slate-800/60 p-5">
                    <div>
                      <label className="mb-1 block text-[10px] font-black uppercase tracking-widest text-slate-600">New password</label>
                      <input type="password" value={newPassword} onChange={(e) => setNewPassword(e.target.value)} placeholder="At least 8 characters" className={inputClass} />
                    </div>
                    <div>
                      <label className="mb-1 block text-[10px] font-black uppercase tracking-widest text-slate-600">Confirm new password</label>
                      <input type="password" value={confirmPassword} onChange={(e) => setConfirmPassword(e.target.value)} className={inputClass} />
                    </div>
                    <button
                      type="button"
                      disabled={savingPassword}
                      onClick={() => void handleChangePassword()}
                      className="flex items-center gap-2 rounded-lg bg-sky-500/15 px-4 py-2 text-[10px] font-black uppercase text-sky-300 transition hover:bg-sky-500/25 disabled:opacity-50"
                    >
                      {savingPassword && <Loader2 className="h-3.5 w-3.5 animate-spin" />}
                      Change Password
                    </button>
                  </div>
                )}
              </div>
            );
          })}
        </div>
      </div>
    </div>
  );
}
