import {pseudonym, randomId} from './pseudonym';
import {
  buildCrowdReportDoc,
  buildRouteReportDoc,
  CrowdReportDoc,
  ReportKind,
  RouteReportDoc,
  validateCrowdReport,
  validateFlag,
  validateRouteReport,
} from './validation';
import {enforce, RateLimitStore, RULES} from '../security/rateLimit';

export type FlagOutcome = 'flagged' | 'duplicate' | 'missing';

/** Persistence for community reports (Firestore in production). */
export interface CommunityStore {
  putRouteReport(id: string, doc: RouteReportDoc): Promise<void>;
  putCrowdReport(id: string, doc: CrowdReportDoc): Promise<void>;
  /** Remembers which reports a user created, only for account deletion. */
  addOwnerRef(uid: string, kind: ReportKind, id: string): Promise<void>;
  /** Records one flag per person and bumps the counter, atomically. */
  flag(
    kind: ReportKind,
    reportId: string,
    flagId: string,
    expireAt: Date
  ): Promise<FlagOutcome>;
}

export interface CommunityDeps {
  store: CommunityStore;
  rate: RateLimitStore;
  salt: string;
  now: () => Date;
}

/**
 * Stores a road report. The document has no user id and a position rounded to
 * about 220 m; the exact position the app sent is discarded.
 */
export async function submitRouteReport(
  deps: CommunityDeps,
  uid: string,
  data: unknown
): Promise<{id: string}> {
  const report = validateRouteReport(data);
  await enforce(
    deps.rate,
    uid,
    [RULES.routeReportBurst, RULES.routeReportDaily],
    deps.now().getTime()
  );
  const id = randomId();
  await deps.store.putRouteReport(id, buildRouteReportDoc(report, deps.now()));
  await deps.store.addOwnerRef(uid, 'route', id);
  return {id};
}

/**
 * Stores a crowd report under an anonymous id derived from (user, stop): the
 * same traveller reporting the same stop again REPLACES their earlier report,
 * so the number of reports is the number of different people.
 */
export async function submitCrowdReport(
  deps: CommunityDeps,
  uid: string,
  data: unknown
): Promise<{id: string}> {
  const report = validateCrowdReport(data);
  await enforce(
    deps.rate,
    uid,
    [RULES.crowdReportBurst, RULES.crowdReportDaily],
    deps.now().getTime()
  );
  const id = pseudonym(deps.salt, 'crowd', uid, report.stopId);
  await deps.store.putCrowdReport(id, buildCrowdReportDoc(report, deps.now()));
  await deps.store.addOwnerRef(uid, 'crowd', id);
  return {id};
}

/**
 * Flags a report as wrong. One flag per person per report; after enough
 * different people flag it the app hides it.
 */
export async function flagReport(
  deps: CommunityDeps,
  uid: string,
  data: unknown
): Promise<{result: FlagOutcome}> {
  const {kind, reportId} = validateFlag(data);
  await enforce(deps.rate, uid, [RULES.flag], deps.now().getTime());
  const flagId = pseudonym(deps.salt, 'flag', uid, kind, reportId);
  const expireAt = new Date(deps.now().getTime() + 24 * 3600 * 1000);
  const result = await deps.store.flag(kind, reportId, flagId, expireAt);
  return {result};
}
