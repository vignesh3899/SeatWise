import {createHmac, randomUUID} from 'node:crypto';

/**
 * An id that cannot be traced back to a user without the server-side secret.
 * Used so report documents carry no user id, yet "one report per person per
 * stop" and "one flag per person per report" can still be enforced.
 */
export function pseudonym(salt: string, ...parts: string[]): string {
  if (salt.length < 16) {
    throw new Error('REPORT_SALT must be at least 16 characters.');
  }
  return createHmac('sha256', salt).update(parts.join('|')).digest('hex').slice(0, 40);
}

/** A random id with no link to anything (route reports). */
export function randomId(): string {
  return randomUUID().replace(/-/g, '');
}
