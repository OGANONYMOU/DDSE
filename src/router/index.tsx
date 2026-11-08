import { lazy, Suspense } from 'react';
import { createBrowserRouter } from 'react-router-dom';
import type { PlatformUser } from '../types/platform';
import AppShell from '../layouts/AppShell';
import { PageLoader } from '../components/ui/SkeletonLoader';
import RouteGuard from '../components/auth/RouteGuard';

// Lazy-loaded pages — each chunk only downloaded when first visited
const DashboardPage        = lazy(() => import('../pages/DashboardPage'));
const ProjectsPage         = lazy(() => import('../pages/ProjectsPage'));
const ProjectDetailPage    = lazy(() => import('../pages/ProjectDetailPage'));
const InspectionsPage      = lazy(() => import('../pages/InspectionsPage'));
const InspectionDetailPage = lazy(() => import('../pages/InspectionDetailPage'));
const InspectionQuestionsPage = lazy(() => import('../pages/InspectionQuestionsPage'));
const InspectionReviewsPage   = lazy(() => import('../pages/InspectionReviewsPage'));
const SafetyPage           = lazy(() => import('../pages/SafetyPage'));
const SafetyDetailPage     = lazy(() => import('../pages/SafetyDetailPage'));
const ReportsPage          = lazy(() => import('../pages/ReportsPage'));
const ReportsDetailPage    = lazy(() => import('../pages/ReportsDetailPage'));
const PersonnelPage        = lazy(() => import('../pages/PersonnelPage'));
const NotificationsPage    = lazy(() => import('../pages/NotificationsPage'));
const SettingsPage         = lazy(() => import('../pages/SettingsPage'));
const AccessDeniedPage     = lazy(() => import('../pages/AccessDeniedPage'));
const AuditLogPage         = lazy(() => import('../pages/AuditLogPage'));
const NotFoundPage         = lazy(() => import('../pages/NotFoundPage'));

// Phase 11 — Enterprise Expansion
const BroadcastPage        = lazy(() => import('../pages/BroadcastPage'));

// Phase 12 — Platform Ecosystem
const SystemHealthPage     = lazy(() => import('../pages/SystemHealthPage'));

// Phase 9 — Committee Records
const CommitteeRecordsPage = lazy(() => import('../pages/CommitteeRecordsPage'));

// Policies Archive
const PoliciesArchivePage  = lazy(() => import('../pages/PoliciesArchivePage'));

const PublicReportPage     = lazy(() => import('../pages/PublicReportPage'));

function Lazy({ children }: { children: React.ReactNode }) {
  return <Suspense fallback={<PageLoader />}>{children}</Suspense>;
}

interface RouterOptions {
  user:     PlatformUser;
  onLogout: () => Promise<void> | void;
}

export function createAppRouter({ user, onLogout }: RouterOptions) {
  return createBrowserRouter([
    {
      path: '/public/reports/:slug',
      element: <Lazy><PublicReportPage /></Lazy>,
    },
    {
      path:    '/',
      element: <AppShell user={user} onLogout={onLogout} />,
      children: [
        { index: true,              element: <Lazy><DashboardPage /></Lazy> },
        { path: 'projects',         element: <Lazy><ProjectsPage /></Lazy> },
        { path: 'projects/:id',     element: <Lazy><ProjectDetailPage /></Lazy> },
        { path: 'inspections',           element: <Lazy><InspectionsPage /></Lazy> },
        { path: 'inspections/questions', element: <Lazy><InspectionQuestionsPage /></Lazy> },
        { path: 'inspections/reviews',   element: <Lazy><InspectionReviewsPage /></Lazy> },
        { path: 'inspections/:id',       element: <Lazy><InspectionDetailPage /></Lazy> },
        { path: 'safety',           element: <Lazy><SafetyPage /></Lazy> },
        { path: 'safety/:id',       element: <Lazy><SafetyDetailPage /></Lazy> },
        { path: 'reports',          element: <Lazy><ReportsPage /></Lazy> },
        { path: 'reports/:id',      element: <Lazy><ReportsDetailPage /></Lazy> },
        {
          path: 'personnel',
          element: (
            <Lazy>
              <RouteGuard permission="personnel.view_all">
                <PersonnelPage />
              </RouteGuard>
            </Lazy>
          ),
        },
        { path: 'notifications',    element: <Lazy><NotificationsPage /></Lazy> },
        { path: 'settings',         element: <Lazy><SettingsPage /></Lazy> },

        // ── Phase 10 additions ──────────────────────────────────────────────
        {
          path: 'audit-log',
          element: (
            <Lazy>
              <RouteGuard permission="audit.view">
                <AuditLogPage />
              </RouteGuard>
            </Lazy>
          ),
        },

        // ── Phase 9 — Committee Records ──────────────────────────────────────
        {
          path: 'committees',
          element: (
            <Lazy>
              <RouteGuard permission="personnel.view_all">
                <CommitteeRecordsPage />
              </RouteGuard>
            </Lazy>
          ),
        },

        // ── Policies Archive ─────────────────────────────────────────────────
        {
          path: 'policies-archive',
          element: (
            <Lazy>
              <RouteGuard permission="policies.view">
                <PoliciesArchivePage />
              </RouteGuard>
            </Lazy>
          ),
        },
        {
          path: 'policieds-archive',
          element: (
            <Lazy>
              <RouteGuard permission="policies.view">
                <PoliciesArchivePage />
              </RouteGuard>
            </Lazy>
          ),
        },

        // ── Phase 11 — Enterprise Expansion ────────────────────────────────
        {
          path: 'broadcasts',
          element: <Lazy><BroadcastPage /></Lazy>,
        },

        // ── Phase 12 — Platform Ecosystem ──────────────────────────────────
        {
          path: 'system-health',
          element: (
            <Lazy>
              <RouteGuard permission="system.audit_logs">
                <SystemHealthPage />
              </RouteGuard>
            </Lazy>
          ),
        },

        { path: 'access-denied',    element: <Lazy><AccessDeniedPage /></Lazy> },
        { path: '*',                element: <Lazy><NotFoundPage /></Lazy> },
      ],
    },
  ]);
}
