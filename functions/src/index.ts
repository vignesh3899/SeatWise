import * as admin from 'firebase-admin';
import {defineSecret} from 'firebase-functions/params';
import {logger} from 'firebase-functions/v2';
import {CallableRequest, HttpsError, onCall} from 'firebase-functions/v2/https';
import {onSchedule} from 'firebase-functions/v2/scheduler';

import {deleteAccountData, ReauthRequiredError} from './account/deleteAccount';
import * as community from './community/reports';
import {ValidationError} from './community/validation';
import {handleRecommend} from './controllers/recommendationController';
import {firestorePurgeStore, purgeExpired} from './maintenance/purge';
import * as proxies from './proxy/proxies';
import {enforce, RateLimitError, RULES} from './security/rateLimit';
import {
  FirestoreCommunityStore,
  FirestoreRateLimitStore,
  FirestoreUserDataStore,
} from './stores/firestoreStores';

admin.initializeApp();
const db = admin.firestore();

// Secrets live in Google Secret Manager (set with `firebase functions:secrets:set`).
// For local emulation they are read from functions/.secret.local via process.env.
const openRouteApiKey = defineSecret('OPEN_ROUTE_API_KEY');
const openWeatherApiKey = defineSecret('OPEN_WEATHER_API_KEY');
const openCellIdApiKey = defineSecret('OPENCELLID_API_KEY');
const reportSalt = defineSecret('REPORT_SALT');

const rate = new FirestoreRateLimitStore(db);

/**
 * Every callable requires Firebase App Check (the request must come from the
 * genuine app) and, below, a signed-in user.
 */
const base = {
  region: 'us-central1',
  cors: true,
  enforceAppCheck: true,
} as const;

function requireUid(request: CallableRequest): string {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'You must be signed in.');
  }
  return request.auth.uid;
}

/** Maps domain errors to the error codes the app understands. */
async function guarded<T>(name: string, fn: () => Promise<T>): Promise<T> {
  try {
    return await fn();
  } catch (e) {
    if (e instanceof HttpsError) throw e;
    if (e instanceof ValidationError) throw new HttpsError('invalid-argument', e.message);
    if (e instanceof RateLimitError) throw new HttpsError('resource-exhausted', e.message);
    if (e instanceof ReauthRequiredError) {
      throw new HttpsError('failed-precondition', e.message);
    }
    if (e instanceof proxies.UpstreamError) {
      logger.warn(`${name}: upstream error`, {status: e.status});
      throw new HttpsError('unavailable', 'The data provider is not available right now.');
    }
    logger.error(`${name} failed`, e);
    throw new HttpsError('internal', 'Something went wrong. Please try again.');
  }
}

/** Reads a secret, falling back to process.env for local emulation. */
function safeSecret(param: ReturnType<typeof defineSecret>, envName: string): string {
  try {
    const value = param.value();
    if (value) return value;
  } catch {
    // Not bound (local emulator): fall through to process.env.
  }
  return process.env[envName] ?? '';
}

function needKey(value: string, name: string): string {
  if (!value) {
    throw new HttpsError('failed-precondition', `${name} is not configured on the server.`);
  }
  return value;
}

function communityDeps() {
  return {
    store: new FirestoreCommunityStore(db),
    rate,
    salt: needKey(safeSecret(reportSalt, 'REPORT_SALT'), 'REPORT_SALT'),
    now: () => new Date(),
  };
}

// --- Health check --------------------------------------------------------------

/** Call this after deploying to confirm functions, auth and App Check work. */
export const ping = onCall(base, (request) => ({
  ok: true,
  signedIn: !!request.auth,
  node: process.version,
  time: new Date().toISOString(),
}));

// --- Recommendation engine -----------------------------------------------------

export const recommendSeat = onCall(
  {...base, secrets: [openRouteApiKey, openWeatherApiKey], memory: '256MiB', timeoutSeconds: 60},
  (request) =>
    guarded('recommendSeat', async () => {
      const uid = requireUid(request);
      await enforce(rate, uid, [RULES.recommend]);
      return handleRecommend(request.data, {
        ors: needKey(safeSecret(openRouteApiKey, 'OPEN_ROUTE_API_KEY'), 'OPEN_ROUTE_API_KEY'),
        weather: safeSecret(openWeatherApiKey, 'OPEN_WEATHER_API_KEY'),
      });
    })
);

// --- API-key proxies -----------------------------------------------------------

export const orsRoute = onCall(
  {...base, secrets: [openRouteApiKey], timeoutSeconds: 40},
  (request) =>
    guarded('orsRoute', async () => {
      const uid = requireUid(request);
      const req = proxies.validateOrsRequest(request.data);
      await enforce(rate, uid, [RULES.ors]);
      return proxies.fetchOrsRoute(
        needKey(safeSecret(openRouteApiKey, 'OPEN_ROUTE_API_KEY'), 'OPEN_ROUTE_API_KEY'),
        req
      );
    })
);

export const weatherProxy = onCall(
  {...base, secrets: [openWeatherApiKey], timeoutSeconds: 30},
  (request) =>
    guarded('weatherProxy', async () => {
      const uid = requireUid(request);
      const req = proxies.validateWeatherRequest(request.data);
      await enforce(rate, uid, [RULES.weather]);
      return proxies.fetchWeather(
        needKey(safeSecret(openWeatherApiKey, 'OPEN_WEATHER_API_KEY'), 'OPEN_WEATHER_API_KEY'),
        req
      );
    })
);

export const towerCount = onCall(
  {...base, secrets: [openCellIdApiKey], timeoutSeconds: 30},
  (request) =>
    guarded('towerCount', async () => {
      const uid = requireUid(request);
      const req = proxies.validateTowerRequest(request.data);
      await enforce(rate, uid, [RULES.towers]);
      return proxies.fetchTowerCount(
        needKey(safeSecret(openCellIdApiKey, 'OPENCELLID_API_KEY'), 'OPENCELLID_API_KEY'),
        req
      );
    })
);

// --- Community reports (the ONLY way to write them) -----------------------------

export const submitRouteReport = onCall({...base, secrets: [reportSalt]}, (request) =>
  guarded('submitRouteReport', () =>
    community.submitRouteReport(communityDeps(), requireUid(request), request.data)
  )
);

export const submitCrowdReport = onCall({...base, secrets: [reportSalt]}, (request) =>
  guarded('submitCrowdReport', () =>
    community.submitCrowdReport(communityDeps(), requireUid(request), request.data)
  )
);

export const flagReport = onCall({...base, secrets: [reportSalt]}, (request) =>
  guarded('flagReport', () =>
    community.flagReport(communityDeps(), requireUid(request), request.data)
  )
);

// --- Account deletion ------------------------------------------------------------

export const deleteUserData = onCall({...base, timeoutSeconds: 120}, (request) =>
  guarded('deleteUserData', async () => {
    const uid = requireUid(request);
    await enforce(rate, uid, [RULES.deleteAccount]);
    const authTime = request.auth?.token?.auth_time as number | undefined;
    return deleteAccountData(new FirestoreUserDataStore(db), uid, authTime, Date.now());
  })
);

// --- Maintenance -----------------------------------------------------------------

/** Daily clean-up so expired reports are removed even without a TTL policy. */
export const purgeExpiredReports = onSchedule(
  {schedule: 'every 24 hours', timeZone: 'Etc/UTC', region: 'us-central1'},
  async () => {
    const deleted = await purgeExpired(firestorePurgeStore(db), new Date());
    logger.info('Purged expired community data', deleted);
  }
);
