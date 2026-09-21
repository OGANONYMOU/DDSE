import { describe, it, expect } from 'vitest';

function normalizePhone(phone: string): string {
  return phone.replace(/[\s\-\(\)]/g, '').replace(/^\+234/, '0');
}

function verifyPasswordResetPhoneMatch(registeredPhone: string, submittedPhone: string): boolean {
  return normalizePhone(registeredPhone) === normalizePhone(submittedPhone);
}

describe('Password Reset Phone Verification', () => {
  it('matches local 080 number with +23480 number', () => {
    expect(verifyPasswordResetPhoneMatch('+2348012345678', '08012345678')).toBe(true);
  });

  it('matches formatted phone numbers with spaces and dashes', () => {
    expect(verifyPasswordResetPhoneMatch('+234 801-234-5678', '080 1234 5678')).toBe(true);
  });

  it('rejects mismatched phone numbers', () => {
    expect(verifyPasswordResetPhoneMatch('08012345678', '08099999999')).toBe(false);
  });
});
