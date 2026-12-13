// Security-rule tests. Run with the Firestore emulator (see package.json):
//   cd firestore-tests && npm install && npm run test:emulator
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, it } from 'node:test';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import { deleteDoc, doc, getDoc, setDoc, updateDoc } from 'firebase/firestore';

let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-seatwise',
    firestore: { rules: readFileSync('../firestore.rules', 'utf8') },
  });
});
after(async () => env.cleanup());
beforeEach(async () => env.clearFirestore());

const alice = () => env.authenticatedContext('alice').firestore();
const bob = () => env.authenticatedContext('bob').firestore();
const anon = () => env.unauthenticatedContext().firestore();

const user = (over = {}) => ({
  email: 'a@example.com',
  displayName: 'Alice',
  photoUrl: null,
  preferShade: true,
  createdAt: '2026-01-01T00:00:00.000Z',
  ...over,
});

const journey = (over = {}) => ({
  userId: 'alice',
  originLabel: 'Bengaluru',
  destinationLabel: 'Mysuru',
  origin: { lat: 12.97, lng: 77.59 },
  destination: { lat: 12.29, lng: 76.64 },
  departureAt: '2026-01-02T05:00:00.000Z',
  createdAt: '2026-01-01T00:00:00.000Z',
  recommendedSide: 'left',
  headline: 'Sit on the LEFT',
  etaSeconds: 11000,
  recommendation: null,
  ...over,
});

const feedback = (over = {}) => ({
  userId: 'alice',
  journeyId: 'j1',
  wasHelpful: true,
  actualSide: 'left',
  rating: 5,
  comment: 'Great',
  createdAt: '2026-01-01T00:00:00.000Z',
  ...over,
});

async function seed(path, data) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), path), data);
  });
}

describe('everything is closed to signed-out users', () => {
  for (const path of ['users/alice', 'journeys/j1', 'feedback/f1', 'route_reports/r1', 'stop_crowd_reports/c1']) {
    it(`read ${path}`, async () => {
      await assertFails(getDoc(doc(anon(), path)));
    });
  }
  it('write a profile', async () => {
    await assertFails(setDoc(doc(anon(), 'users/alice'), user()));
  });
});

describe('users', () => {
  it('can create and read their own valid profile', async () => {
    await assertSucceeds(setDoc(doc(alice(), 'users/alice'), user()));
    await assertSucceeds(getDoc(doc(alice(), 'users/alice')));
  });
  it('cannot read or write another user profile', async () => {
    await seed('users/alice', user());
    await assertFails(getDoc(doc(bob(), 'users/alice')));
    await assertFails(setDoc(doc(bob(), 'users/alice'), user()));
    await assertFails(setDoc(doc(bob(), 'users/carol'), user()));
  });
  it('rejects unknown fields, wrong types and oversized values', async () => {
    const ref = doc(alice(), 'users/alice');
    await assertFails(setDoc(ref, user({ isAdmin: true })));
    await assertFails(setDoc(ref, user({ preferShade: 'yes' })));
    await assertFails(setDoc(ref, user({ displayName: 'x'.repeat(101) })));
    await assertFails(setDoc(ref, { email: 'a@example.com' }));
  });
  it('can save valid seat preferences, but not junk', async () => {
    await seed('users/alice', user());
    const ref = doc(alice(), 'users/alice');
    await assertSucceeds(
      updateDoc(ref, { seatPreferences: { windowSeat: true, layoutId: '2x2' } }),
    );
    await assertFails(updateDoc(ref, { seatPreferences: { windowSeat: 'x' } }));
    await assertFails(updateDoc(ref, { seatPreferences: { hacker: true } }));
    await assertFails(updateDoc(ref, { seatPreferences: { layoutId: 'x'.repeat(41) } }));
  });
  it('cannot delete their profile directly (the Cloud Function does)', async () => {
    await seed('users/alice', user());
    await assertFails(deleteDoc(doc(alice(), 'users/alice')));
  });
});

describe('journeys', () => {
  it('owner can create, read and delete', async () => {
    await assertSucceeds(setDoc(doc(alice(), 'journeys/j1'), journey()));
    await assertSucceeds(getDoc(doc(alice(), 'journeys/j1')));
    await assertSucceeds(deleteDoc(doc(alice(), 'journeys/j1')));
  });
  it('cannot create a journey owned by someone else', async () => {
    await assertFails(setDoc(doc(alice(), 'journeys/j1'), journey({ userId: 'bob' })));
  });
  it('rejects extra fields, bad coordinates and bad sides', async () => {
    const ref = doc(alice(), 'journeys/j1');
    await assertFails(setDoc(ref, journey({ admin: true })));
    await assertFails(setDoc(ref, journey({ origin: { lat: 999, lng: 0 } })));
    await assertFails(setDoc(ref, journey({ recommendedSide: 'up' })));
    await assertFails(setDoc(ref, journey({ headline: 'x'.repeat(501) })));
  });
  it('OWNERSHIP CANNOT BE CHANGED: every update is denied', async () => {
    await seed('journeys/j1', journey());
    const ref = doc(alice(), 'journeys/j1');
    await assertFails(updateDoc(ref, { userId: 'bob' }));
    await assertFails(updateDoc(ref, { headline: 'edited' }));
    await assertFails(setDoc(ref, journey({ userId: 'bob' })));
  });
  it('other users can neither read nor delete it', async () => {
    await seed('journeys/j1', journey());
    await assertFails(getDoc(doc(bob(), 'journeys/j1')));
    await assertFails(deleteDoc(doc(bob(), 'journeys/j1')));
  });
});

describe('feedback', () => {
  it('owner can create and read; nobody can edit or delete', async () => {
    await assertSucceeds(setDoc(doc(alice(), 'feedback/f1'), feedback()));
    await assertSucceeds(getDoc(doc(alice(), 'feedback/f1')));
    await assertFails(updateDoc(doc(alice(), 'feedback/f1'), { rating: 1 }));
    await assertFails(deleteDoc(doc(alice(), 'feedback/f1')));
  });
  it('cannot write as someone else or with invalid values', async () => {
    const ref = doc(alice(), 'feedback/f1');
    await assertFails(setDoc(ref, feedback({ userId: 'bob' })));
    await assertFails(setDoc(ref, feedback({ rating: 9 })));
    await assertFails(setDoc(ref, feedback({ rating: 4.5 })));
    await assertFails(setDoc(ref, feedback({ comment: 'x'.repeat(1001) })));
    await assertFails(setDoc(ref, feedback({ extra: 1 })));
  });
  it('is private to its author', async () => {
    await seed('feedback/f1', feedback());
    await assertFails(getDoc(doc(bob(), 'feedback/f1')));
  });
});

describe('community reports: server-written only', () => {
  const report = {
    type: 'hazard', severity: 'low', note: '', lat: 12.972, lng: 77.594,
    cellId: '129_775', createdAt: new Date(), expireAt: new Date(), flagCount: 0,
  };
  it('signed-in users can read', async () => {
    await seed('route_reports/r1', report);
    await seed('stop_crowd_reports/c1', { stopId: 'n1', level: 'low', cellId: '1_1', flagCount: 0 });
    await assertSucceeds(getDoc(doc(bob(), 'route_reports/r1')));
    await assertSucceeds(getDoc(doc(bob(), 'stop_crowd_reports/c1')));
  });
  it('NO client can create, edit or delete a report', async () => {
    await seed('route_reports/r1', report);
    await assertFails(setDoc(doc(alice(), 'route_reports/new'), report));
    await assertFails(setDoc(doc(alice(), 'stop_crowd_reports/new'), { stopId: 'n1', level: 'low' }));
    await assertFails(updateDoc(doc(alice(), 'route_reports/r1'), { flagCount: 99 }));
    await assertFails(deleteDoc(doc(alice(), 'route_reports/r1')));
  });
});

describe('server-only collections are closed to clients', () => {
  for (const path of ['rate_limits/alice', 'report_owners/alice', 'report_flags/x']) {
    it(path, async () => {
      await seed(path, { x: 1 });
      await assertFails(getDoc(doc(alice(), path)));
      await assertFails(setDoc(doc(alice(), path), { x: 2 }));
      await assertFails(deleteDoc(doc(alice(), path)));
    });
  }
});

describe('unknown collections are closed', () => {
  it('cannot write anywhere else', async () => {
    await assertFails(setDoc(doc(alice(), 'anything/else'), { a: 1 }));
    assert.ok(true);
  });
});
