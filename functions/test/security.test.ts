import assert from 'node:assert/strict';
import {describe, it} from 'node:test';

import {
  deleteAccountData,
  MAX_AUTH_AGE_SECONDS,
  ReauthRequiredError,
  UserDataStore,
} from '../src/account/deleteAccount';
import {ReportKind} from '../src/community/validation';
import {purgeExpired, PurgeStore} from '../src/maintenance/purge';
import {enforce, evaluate, MemoryRateLimitStore, RateLimitError} from '../src/security/rateLimit';

const rule = {name: 'r', max: 3, windowMs: 60_000};

describe('rate limit window', () => {
  it('allows up to max, then denies with a retry time', () => {
    let events: number[] = [];
    for (let i = 0; i < 3; i++) {
      const r = evaluate(events, 1000 + i, rule);
      assert.ok(r.allowed);
      events = r.events;
    }
    const denied = evaluate(events, 5000, rule);
    assert.equal(denied.allowed, false);
    // Oldest event at t=1000 expires at 61000; now=5000 -> 56 s.
    assert.equal(denied.retryAfterSeconds, 56);
  });

  it('forgets events outside the window', () => {
    const r = evaluate([0, 1, 2], 120_000, rule);
    assert.ok(r.allowed);
    assert.deepEqual(r.events, [120_000]);
  });

  it('enforces several rules together and only records allowed requests', async () => {
    const store = new MemoryRateLimitStore();
    const burst = {name: 'burst', max: 2, windowMs: 60_000};
    const daily = {name: 'daily', max: 3, windowMs: 86_400_000};
    await enforce(store, 'u', [burst, daily], 0);
    await enforce(store, 'u', [burst, daily], 1);
    await assert.rejects(() => enforce(store, 'u', [burst, daily], 2), RateLimitError);
    // The denied request did not consume the daily allowance.
    assert.equal(store.data.get('u')!.daily.length, 2);
    await enforce(store, 'u', [burst, daily], 70_000);
    await assert.rejects(() => enforce(store, 'u', [burst, daily], 80_000), RateLimitError);
  });
});

class RecordingStore implements UserDataStore {
  calls: string[] = [];
  async deleteByUser(c: 'journeys' | 'feedback') {
    this.calls.push(`deleteByUser:${c}`);
    return c === 'journeys' ? 4 : 2;
  }
  async deleteUserDocument() {
    this.calls.push('userDoc');
  }
  async getOwnerRefs() {
    return {route: ['r1', 'r2'], crowd: ['c1']} as Record<ReportKind, string[]>;
  }
  async deleteReports(kind: ReportKind, ids: string[]) {
    this.calls.push(`reports:${kind}:${ids.length}`);
    return ids.length;
  }
  async deleteOwnerRefs() {
    this.calls.push('owners');
  }
  async deleteRateLimits() {
    this.calls.push('rate');
  }
  async deleteAuthUser() {
    this.calls.push('auth');
  }
}

describe('account deletion', () => {
  const now = 1_700_000_000_000;

  it('deletes everything and removes the sign-in account LAST', async () => {
    const s = new RecordingStore();
    const summary = await deleteAccountData(s, 'u1', now / 1000 - 30, now);
    assert.deepEqual(summary, {journeys: 4, feedback: 2, routeReports: 2, crowdReports: 1});
    assert.equal(s.calls[s.calls.length - 1], 'auth');
    assert.ok(s.calls.includes('userDoc') && s.calls.includes('owners') && s.calls.includes('rate'));
    assert.ok(s.calls.indexOf('reports:route:2') < s.calls.indexOf('auth'));
  });

  it('requires a recent sign-in and touches nothing otherwise', async () => {
    const s = new RecordingStore();
    await assert.rejects(
      () => deleteAccountData(s, 'u1', now / 1000 - MAX_AUTH_AGE_SECONDS - 1, now),
      ReauthRequiredError
    );
    await assert.rejects(() => deleteAccountData(s, 'u1', undefined, now), ReauthRequiredError);
    assert.deepEqual(s.calls, []);
  });
});

describe('purge', () => {
  it('drains each collection in batches and reports counts', async () => {
    const remaining: Record<string, number> = {route_reports: 950, stop_crowd_reports: 10, report_flags: 0};
    const store: PurgeStore = {
      async deleteExpired(collection, _before, limit) {
        const n = Math.min(limit, remaining[collection]);
        remaining[collection] -= n;
        return n;
      },
    };
    const out = await purgeExpired(store, new Date(), 400);
    assert.deepEqual(out, {route_reports: 950, stop_crowd_reports: 10, report_flags: 0});
  });

  it('is bounded so one run can never loop forever', async () => {
    let calls = 0;
    const store: PurgeStore = {
      async deleteExpired(_c, _b, limit) {
        calls++;
        return limit;
      },
    };
    await purgeExpired(store, new Date(), 10, 5);
    assert.equal(calls, 15); // 3 collections x 5 batches
  });
});
