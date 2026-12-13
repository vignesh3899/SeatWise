import {ReportKind} from '../community/validation';

/** Everything the account-deletion flow touches (Firestore + Auth in prod). */
export interface UserDataStore {
  deleteByUser(collection: 'journeys' | 'feedback', uid: string): Promise<number>;
  deleteUserDocument(uid: string): Promise<void>;
  getOwnerRefs(uid: string): Promise<Record<ReportKind, string[]>>;
  deleteReports(kind: ReportKind, ids: string[]): Promise<number>;
  deleteOwnerRefs(uid: string): Promise<void>;
  deleteRateLimits(uid: string): Promise<void>;
  deleteAuthUser(uid: string): Promise<void>;
}

export class ReauthRequiredError extends Error {
  constructor() {
    super('Please sign in again before deleting your account.');
    this.name = 'ReauthRequiredError';
  }
}

export interface DeletionSummary {
  journeys: number;
  feedback: number;
  routeReports: number;
  crowdReports: number;
}

/** A sign-in older than this is not trusted for a destructive action. */
export const MAX_AUTH_AGE_SECONDS = 5 * 60;

/**
 * Deletes everything held about [uid], then the sign-in account itself LAST,
 * so a failure part-way leaves a retryable state rather than orphaned data.
 */
export async function deleteAccountData(
  store: UserDataStore,
  uid: string,
  authTimeSeconds: number | undefined,
  nowMs: number
): Promise<DeletionSummary> {
  if (
    authTimeSeconds === undefined ||
    nowMs / 1000 - authTimeSeconds > MAX_AUTH_AGE_SECONDS
  ) {
    throw new ReauthRequiredError();
  }

  const journeys = await store.deleteByUser('journeys', uid);
  const feedback = await store.deleteByUser('feedback', uid);

  const refs = await store.getOwnerRefs(uid);
  const routeReports = await store.deleteReports('route', refs.route);
  const crowdReports = await store.deleteReports('crowd', refs.crowd);

  await store.deleteOwnerRefs(uid);
  await store.deleteRateLimits(uid);
  await store.deleteUserDocument(uid);
  await store.deleteAuthUser(uid);

  return {journeys, feedback, routeReports, crowdReports};
}
