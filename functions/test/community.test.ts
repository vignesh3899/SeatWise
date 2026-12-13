import assert from 'node:assert/strict';
import {describe, it} from 'node:test';

import {
  CommunityDeps,
  CommunityStore,
  FlagOutcome,
  flagReport,
  submitCrowdReport,
  submitRouteReport,
} from '../src/community/reports';
import {
  cellId,
  coarsen,
  CrowdReportDoc,
  ReportKind,
  RouteReportDoc,
  sanitizeNote,
  ValidationError,
  validateCrowdReport,
  validateRouteReport,
} from '../src/community/validation';
import {pseudonym} from '../src/community/pseudonym';
import {MemoryRateLimitStore, RateLimitError} from '../src/security/rateLimit';

const SALT = 'a-test-salt-that-is-long-enough';

class MemoryCommunityStore implements CommunityStore {
  routes = new Map<string, RouteReportDoc>();
  crowds = new Map<string, CrowdReportDoc>();
  owners = new Map<string, {route: string[]; crowd: string[]}>();
  flags = new Set<string>();

  async putRouteReport(id: string, doc: RouteReportDoc) {
    this.routes.set(id, doc);
  }
  async putCrowdReport(id: string, doc: CrowdReportDoc) {
    this.crowds.set(id, doc);
  }
  async addOwnerRef(uid: string, kind: ReportKind, id: string) {
    const o = this.owners.get(uid) ?? {route: [], crowd: []};
    if (!o[kind].includes(id)) o[kind].push(id);
    this.owners.set(uid, o);
  }
  async flag(kind: ReportKind, reportId: string, flagId: string): Promise<FlagOutcome> {
    const report = kind === 'route' ? this.routes.get(reportId) : this.crowds.get(reportId);
    if (!report) return 'missing';
    if (this.flags.has(flagId)) return 'duplicate';
    this.flags.add(flagId);
    report.flagCount += 1;
    return 'flagged';
  }
}

function deps(now = new Date('2026-01-01T12:00:00Z')): CommunityDeps & {store: MemoryCommunityStore} {
  return {store: new MemoryCommunityStore(), rate: new MemoryRateLimitStore(), salt: SALT, now: () => now};
}

const goodRoute = {type: 'hazard', severity: 'high', note: 'Fallen tree', lat: 12.97161, lng: 77.59456};

describe('validation', () => {
  it('rounds positions to the ~220 m privacy grid', () => {
    assert.equal(coarsen(12.97161), 12.972);
    assert.equal(coarsen(77.59456), 77.594);
    assert.equal(coarsen(-3.0501), -3.05);
    // Never more than half a grid step from the truth.
    for (const v of [12.97161, 0.0011, -33.8688, 179.9999]) {
      assert.ok(Math.abs(coarsen(v) - v) <= 0.0011);
    }
  });

  it('computes the same grid cell as the app (RouteMath.cellId)', () => {
    assert.equal(cellId(-3.05, -77.01), '-31_-771');
    assert.equal(cellId(12.97161, 77.59456), '129_775');
    assert.equal(cellId(0.05, 0.05), '0_0');
  });

  it('accepts a valid route report', () => {
    const r = validateRouteReport(goodRoute);
    assert.equal(r.type, 'hazard');
    assert.equal(r.note, 'Fallen tree');
  });

  it('rejects bad types, severities and coordinates', () => {
    for (const bad of [
      {...goodRoute, type: 'ufo'},
      {...goodRoute, severity: 'extreme'},
      {...goodRoute, lat: 91},
      {...goodRoute, lng: -181},
      {...goodRoute, lat: '12'},
      {...goodRoute, lat: 0, lng: 0},
      {...goodRoute, lat: NaN},
      null,
      'text',
      [],
    ]) {
      assert.throws(() => validateRouteReport(bad), ValidationError);
    }
  });

  it('cleans notes and rejects links, phone numbers and long text', () => {
    assert.equal(sanitizeNote('  Big   pothole\n here  '), 'Big pothole here');
    assert.equal(sanitizeNote(undefined), '');
    assert.equal(sanitizeNote('a\u0000b'), 'a b');
    assert.throws(() => sanitizeNote('see https://spam.example'), ValidationError);
    assert.throws(() => sanitizeNote('visit www.spam.com'), ValidationError);
    assert.throws(() => sanitizeNote('call +91 98765 43210 now'), ValidationError);
    assert.throws(() => sanitizeNote('x'.repeat(141)), ValidationError);
    assert.throws(() => sanitizeNote(42), ValidationError);
    assert.equal(sanitizeNote('x'.repeat(140)).length, 140);
  });

  it('validates crowd reports (OSM stop ids only)', () => {
    assert.equal(validateCrowdReport({stopId: 'n123', level: 'low', lat: 1, lng: 2}).stopId, 'n123');
    for (const bad of [
      {stopId: 'x1', level: 'low', lat: 1, lng: 2},
      {stopId: 'n12; drop', level: 'low', lat: 1, lng: 2},
      {stopId: 'n1', level: 'packed', lat: 1, lng: 2},
      {stopId: 'n1', level: 'low'},
    ]) {
      assert.throws(() => validateCrowdReport(bad), ValidationError);
    }
  });
});

describe('submitRouteReport', () => {
  it('stores a report with NO user id and a coarse position', async () => {
    const d = deps();
    const {id} = await submitRouteReport(d, 'user-abc-123', goodRoute);
    const doc = d.store.routes.get(id)!;
    assert.equal(doc.lat, 12.972);
    assert.equal(doc.lng, 77.594);
    assert.equal(doc.flagCount, 0);
    assert.equal(doc.expireAt.getTime() - doc.createdAt.getTime(), 24 * 3600 * 1000);
    // The stored document and its id must not contain the user id.
    assert.ok(!JSON.stringify(doc).includes('user-abc-123'));
    assert.ok(!id.includes('user-abc-123'));
    assert.deepEqual(Object.keys(doc).sort(), [
      'cellId', 'createdAt', 'expireAt', 'flagCount', 'lat', 'lng', 'note', 'severity', 'type',
    ]);
    // The exact position is not stored anywhere.
    assert.ok(!JSON.stringify(doc).includes('12.97161'));
  });

  it('remembers ownership privately, for account deletion only', async () => {
    const d = deps();
    const {id} = await submitRouteReport(d, 'u1', goodRoute);
    assert.deepEqual(d.store.owners.get('u1')?.route, [id]);
  });

  it('gives every report a different, unlinkable id', async () => {
    const d = deps();
    const a = await submitRouteReport(d, 'u1', goodRoute);
    const b = await submitRouteReport(d, 'u1', goodRoute);
    assert.notEqual(a.id, b.id);
  });

  it('rate-limits bursts (3 per 10 minutes) per user, not globally', async () => {
    const d = deps();
    for (let i = 0; i < 3; i++) await submitRouteReport(d, 'u1', goodRoute);
    await assert.rejects(() => submitRouteReport(d, 'u1', goodRoute), RateLimitError);
    // Another user is unaffected.
    await submitRouteReport(d, 'u2', goodRoute);
    assert.equal(d.store.routes.size, 4);
  });

  it('does not store or count an invalid request', async () => {
    const d = deps();
    await assert.rejects(() => submitRouteReport(d, 'u1', {...goodRoute, type: 'nope'}), ValidationError);
    assert.equal(d.store.routes.size, 0);
    // The failed attempt did not use up allowance.
    for (let i = 0; i < 3; i++) await submitRouteReport(d, 'u1', goodRoute);
  });
});

describe('submitCrowdReport', () => {
  const crowd = (level = 'high') => ({stopId: 'n42', level, lat: 12.9, lng: 77.5});

  it('uses an anonymous id that is stable per person and stop', async () => {
    const d = deps();
    const a = await submitCrowdReport(d, 'u1', crowd('low'));
    const b = await submitCrowdReport(d, 'u1', crowd('high'));
    assert.equal(a.id, b.id); // the same person REPLACES their report
    assert.equal(d.store.crowds.size, 1);
    assert.equal(d.store.crowds.get(a.id)!.level, 'high');
  });

  it('counts different people as different reports', async () => {
    const d = deps();
    await submitCrowdReport(d, 'u1', crowd());
    await submitCrowdReport(d, 'u2', crowd());
    assert.equal(d.store.crowds.size, 2);
  });

  it('contains no user id and cannot be traced without the secret', async () => {
    const d = deps();
    const {id} = await submitCrowdReport(d, 'user-xyz', crowd());
    assert.ok(!JSON.stringify(d.store.crowds.get(id)).includes('user-xyz'));
    assert.ok(!id.includes('user-xyz'));
    assert.notEqual(pseudonym(SALT, 'crowd', 'user-xyz', 'n42'), pseudonym('another-long-salt-value-1', 'crowd', 'user-xyz', 'n42'));
  });

  it('refuses to work without a proper secret salt', () => {
    assert.throws(() => pseudonym('short', 'x'));
  });
});

describe('flagReport', () => {
  it('counts each person once per report', async () => {
    const d = deps();
    const {id} = await submitRouteReport(d, 'author', goodRoute);
    assert.deepEqual(await flagReport(d, 'u1', {kind: 'route', reportId: id}), {result: 'flagged'});
    assert.deepEqual(await flagReport(d, 'u1', {kind: 'route', reportId: id}), {result: 'duplicate'});
    assert.deepEqual(await flagReport(d, 'u2', {kind: 'route', reportId: id}), {result: 'flagged'});
    assert.equal(d.store.routes.get(id)!.flagCount, 2);
  });

  it('reports a missing report and rejects malformed ids', async () => {
    const d = deps();
    assert.deepEqual(
      await flagReport(d, 'u1', {kind: 'route', reportId: 'a'.repeat(32)}),
      {result: 'missing'}
    );
    await assert.rejects(() => flagReport(d, 'u1', {kind: 'route', reportId: '../etc'}), ValidationError);
    await assert.rejects(() => flagReport(d, 'u1', {kind: 'other', reportId: 'a'.repeat(32)}), ValidationError);
  });
});
