/**
 * Per-user rate limiting backed by a small Firestore document, plus the pure
 * sliding-window logic that decides allow / deny.
 */

export interface RateRule {
  name: string;
  max: number;
  windowMs: number;
}

const MIN = 60 * 1000;
const HOUR = 60 * MIN;

export const RULES = {
  routeReportBurst: {name: 'routeReportBurst', max: 3, windowMs: 10 * MIN},
  routeReportDaily: {name: 'routeReportDaily', max: 15, windowMs: 24 * HOUR},
  crowdReportBurst: {name: 'crowdReportBurst', max: 10, windowMs: 10 * MIN},
  crowdReportDaily: {name: 'crowdReportDaily', max: 60, windowMs: 24 * HOUR},
  flag: {name: 'flag', max: 20, windowMs: HOUR},
  ors: {name: 'ors', max: 60, windowMs: HOUR},
  weather: {name: 'weather', max: 240, windowMs: HOUR},
  towers: {name: 'towers', max: 60, windowMs: HOUR},
  recommend: {name: 'recommend', max: 30, windowMs: HOUR},
  deleteAccount: {name: 'deleteAccount', max: 3, windowMs: HOUR},
} satisfies Record<string, RateRule>;

export class RateLimitError extends Error {
  constructor(public readonly retryAfterSeconds: number) {
    super(`Too many requests. Try again in ${retryAfterSeconds} seconds.`);
    this.name = 'RateLimitError';
  }
}

export interface RuleResult {
  allowed: boolean;
  /** Timestamps still inside the window (plus now, when allowed). */
  events: number[];
  retryAfterSeconds: number;
}

/** Pure sliding-window check for a single rule. */
export function evaluate(events: number[], now: number, rule: RateRule): RuleResult {
  const recent = events.filter((t) => now - t < rule.windowMs);
  if (recent.length >= rule.max) {
    const oldest = Math.min(...recent);
    return {
      allowed: false,
      events: recent,
      retryAfterSeconds: Math.max(1, Math.ceil((oldest + rule.windowMs - now) / 1000)),
    };
  }
  return {allowed: true, events: [...recent, now], retryAfterSeconds: 0};
}

export type EventMap = Record<string, number[]>;

/** Atomic read-modify-write of a user's event history. */
export interface RateLimitStore {
  transact<T>(
    uid: string,
    fn: (events: EventMap) => {next: EventMap | null; result: T}
  ): Promise<T>;
}

/**
 * Checks ALL [rules] for [uid]. Records the request only if every rule allows
 * it (a denied request never uses up allowance); otherwise throws
 * [RateLimitError].
 */
export async function enforce(
  store: RateLimitStore,
  uid: string,
  rules: RateRule[],
  now: number = Date.now()
): Promise<void> {
  const retry = await store.transact(uid, (events) => {
    const next: EventMap = {...events};
    let denied = 0;
    for (const rule of rules) {
      const r = evaluate(events[rule.name] ?? [], now, rule);
      if (!r.allowed) denied = Math.max(denied, r.retryAfterSeconds);
      next[rule.name] = r.events;
    }
    return denied > 0 ? {next: null, result: denied} : {next, result: 0};
  });
  if (retry > 0) throw new RateLimitError(retry);
}

/** In-memory store for tests and local use. */
export class MemoryRateLimitStore implements RateLimitStore {
  readonly data = new Map<string, EventMap>();

  async transact<T>(
    uid: string,
    fn: (events: EventMap) => {next: EventMap | null; result: T}
  ): Promise<T> {
    const {next, result} = fn(this.data.get(uid) ?? {});
    if (next) this.data.set(uid, next);
    return result;
  }
}
