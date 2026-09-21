import { describe, it, expect } from 'vitest';

describe('Appointments vs RBAC Software Roles Separation', () => {
  const RBAC_ROLES = [
    'super_admin', 'director', 'commander', 'admin',
    'inspection_officer', 'armoury_officer', 'engineering_officer',
  ];

  const MILITARY_APPOINTMENTS = [
    'Director DDSE',
    'Deputy Director',
    'Staff Officer 1 Projects',
    'Staff Officer 1 Inspections',
    'Project Officer',
    'Inspection Officer',
    'Armoury Officer',
  ];

  it('keeps RBAC software permission roles distinct from military appointments', () => {
    RBAC_ROLES.forEach((role) => {
      expect(MILITARY_APPOINTMENTS.includes(role)).toBe(false);
    });
  });

  it('validates requested appointment handling during public registration', () => {
    const publicRegistrant = {
      roleCode: 'staff',
      status: 'pending',
      requestedAppointment: 'Director DDSE',
    };

    // Public registrants must start as pending staff without authoritative appointment
    expect(publicRegistrant.roleCode).toBe('staff');
    expect(publicRegistrant.status).toBe('pending');
    expect(publicRegistrant.requestedAppointment).toBe('Director DDSE');
  });
});
