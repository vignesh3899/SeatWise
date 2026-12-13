/**
 * Validation and anonymisation for community reports.
 *
 * Everything a client sends is untrusted. These pure functions decide what is
 * acceptable and build the document that is stored, which deliberately holds
 * NO user id and only a coarsened position.
 */

export const ROUTE_REPORT_TYPES = [
  'accident',
  'closure',
  'hazard',
  'flooding',
  'poorRoad',
  'poorLighting',
  'breakdown',
  'other',
] as const;
export const SEVERITIES = ['low', 'medium', 'high'] as const;
export const CROWD_LEVELS = ['low', 'medium', 'high'] as const;

export type RouteReportType = (typeof ROUTE_REPORT_TYPES)[number];
export type Severity = (typeof SEVERITIES)[number];
export type CrowdLevel = (typeof CROWD_LEVELS)[number];

/** Report positions are rounded to this grid (about 220 m). */
export const COARSE_STEP_DEGREES = 0.002;
export const NOTE_MAX_LENGTH = 140;
export const ROUTE_REPORT_TTL_MS = 24 * 3600 * 1000;
export const CROWD_REPORT_TTL_MS = 6 * 3600 * 1000;

export class ValidationError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'ValidationError';
  }
}

function asObject(data: unknown): Record<string, unknown> {
  if (typeof data !== 'object' || data === null || Array.isArray(data)) {
    throw new ValidationError('Request must be an object.');
  }
  return data as Record<string, unknown>;
}

function inRange(value: unknown, name: string, min: number, max: number): number {
  if (typeof value !== 'number' || !Number.isFinite(value)) {
    throw new ValidationError(`${name} must be a number.`);
  }
  if (value < min || value > max) {
    throw new ValidationError(`${name} is out of range.`);
  }
  return value;
}

function oneOf<T extends string>(
  value: unknown,
  name: string,
  allowed: readonly T[]
): T {
  if (typeof value !== 'string' || !(allowed as readonly string[]).includes(value)) {
    throw new ValidationError(`${name} is not an allowed value.`);
  }
  return value as T;
}

export function parseCoordinates(
  lat: unknown,
  lng: unknown
): {lat: number; lng: number} {
  const la = inRange(lat, 'lat', -90, 90);
  const ln = inRange(lng, 'lng', -180, 180);
  if (la === 0 && ln === 0) throw new ValidationError('Invalid position.');
  return {lat: la, lng: ln};
}

/** Rounds to the privacy grid so the exact position is never stored. */
export function coarsen(value: number, step = COARSE_STEP_DEGREES): number {
  return Number((Math.round(value / step) * step).toFixed(3));
}

/**
 * Coarse 0.1 degree grid cell used to query a route. Identical to the app's
 * `RouteMath.cellId`.
 */
export function cellId(lat: number, lng: number): string {
  return `${Math.floor(lat * 10)}_${Math.floor(lng * 10)}`;
}

/** Cleans a free-text note; rejects links and phone numbers (spam/doxxing). */
export function sanitizeNote(raw: unknown): string {
  if (raw === undefined || raw === null || raw === '') return '';
  if (typeof raw !== 'string') throw new ValidationError('note must be text.');
  // Strip control characters, collapse whitespace.
  const clean = raw
    // eslint-disable-next-line no-control-regex
    .replace(/[\u0000-\u001F\u007F]/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
  if (clean.length > NOTE_MAX_LENGTH) {
    throw new ValidationError(`note must be at most ${NOTE_MAX_LENGTH} characters.`);
  }
  if (/(https?:\/\/|www\.|\.com\b|\.in\b|\.net\b|\.org\b)/i.test(clean)) {
    throw new ValidationError('Links are not allowed in notes.');
  }
  if (/\+?\d[\d\s().-]{8,}\d/.test(clean)) {
    throw new ValidationError('Phone numbers are not allowed in notes.');
  }
  return clean;
}

export interface ValidRouteReport {
  type: RouteReportType;
  severity: Severity;
  note: string;
  lat: number;
  lng: number;
}

export function validateRouteReport(data: unknown): ValidRouteReport {
  const d = asObject(data);
  const {lat, lng} = parseCoordinates(d.lat, d.lng);
  return {
    type: oneOf(d.type, 'type', ROUTE_REPORT_TYPES),
    severity: oneOf(d.severity, 'severity', SEVERITIES),
    note: sanitizeNote(d.note),
    lat,
    lng,
  };
}

export interface RouteReportDoc {
  type: RouteReportType;
  severity: Severity;
  note: string;
  /** Rounded to about 220 m. */
  lat: number;
  lng: number;
  cellId: string;
  createdAt: Date;
  expireAt: Date;
  flagCount: number;
}

export function buildRouteReportDoc(r: ValidRouteReport, now: Date): RouteReportDoc {
  return {
    type: r.type,
    severity: r.severity,
    note: r.note,
    lat: coarsen(r.lat),
    lng: coarsen(r.lng),
    // The cell comes from the real position so it matches the cells a route
    // crosses; a 0.1 degree cell reveals nothing about where exactly.
    cellId: cellId(r.lat, r.lng),
    createdAt: now,
    expireAt: new Date(now.getTime() + ROUTE_REPORT_TTL_MS),
    flagCount: 0,
  };
}

export interface ValidCrowdReport {
  stopId: string;
  level: CrowdLevel;
  lat: number;
  lng: number;
}

/** OpenStreetMap ids look like n123, w456, r789. */
const STOP_ID = /^[nwr][0-9]{1,15}$/;

export function validateCrowdReport(data: unknown): ValidCrowdReport {
  const d = asObject(data);
  if (typeof d.stopId !== 'string' || !STOP_ID.test(d.stopId)) {
    throw new ValidationError('stopId is not valid.');
  }
  // The stop's own (public map) position, used only to bucket the report.
  const {lat, lng} = parseCoordinates(d.lat, d.lng);
  return {stopId: d.stopId, level: oneOf(d.level, 'level', CROWD_LEVELS), lat, lng};
}

export interface CrowdReportDoc {
  stopId: string;
  level: CrowdLevel;
  cellId: string;
  createdAt: Date;
  expireAt: Date;
  flagCount: number;
}

export function buildCrowdReportDoc(r: ValidCrowdReport, now: Date): CrowdReportDoc {
  return {
    stopId: r.stopId,
    level: r.level,
    cellId: cellId(r.lat, r.lng),
    createdAt: now,
    expireAt: new Date(now.getTime() + CROWD_REPORT_TTL_MS),
    flagCount: 0,
  };
}

export type ReportKind = 'route' | 'crowd';

const REPORT_ID = /^[A-Za-z0-9_-]{16,64}$/;

export function validateFlag(data: unknown): {kind: ReportKind; reportId: string} {
  const d = asObject(data);
  const kind = oneOf(d.kind, 'kind', ['route', 'crowd'] as const);
  if (typeof d.reportId !== 'string' || !REPORT_ID.test(d.reportId)) {
    throw new ValidationError('reportId is not valid.');
  }
  return {kind, reportId: d.reportId};
}
