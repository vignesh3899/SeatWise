import {GeoCoord} from '../models/types';

/** Pure geodesy helpers, mirroring the Dart `Geo` class. */

const EARTH_RADIUS_M = 6371000.0;
const toRad = (deg: number): number => (deg * Math.PI) / 180.0;
const toDeg = (rad: number): number => (rad * 180.0) / Math.PI;

export function distanceMeters(a: GeoCoord, b: GeoCoord): number {
  const dLat = toRad(b.lat - a.lat);
  const dLng = toRad(b.lng - a.lng);
  const lat1 = toRad(a.lat);
  const lat2 = toRad(b.lat);
  const h =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(lat1) * Math.cos(lat2) * Math.sin(dLng / 2) ** 2;
  return 2 * EARTH_RADIUS_M * Math.asin(Math.min(1.0, Math.sqrt(h)));
}

export function bearingDegrees(from: GeoCoord, to: GeoCoord): number {
  const lat1 = toRad(from.lat);
  const lat2 = toRad(to.lat);
  const dLng = toRad(to.lng - from.lng);
  const y = Math.sin(dLng) * Math.cos(lat2);
  const x =
    Math.cos(lat1) * Math.sin(lat2) -
    Math.sin(lat1) * Math.cos(lat2) * Math.cos(dLng);
  return (toDeg(Math.atan2(y, x)) + 360.0) % 360.0;
}

export function normalizeSignedDegrees(deg: number): number {
  let d = (deg + 180.0) % 360.0;
  if (d < 0) d += 360.0;
  return d - 180.0;
}

/** +1 = right of travel, -1 = left, 0 = straight ahead/behind. */
export function sideOfHeading(heading: number, targetBearing: number): number {
  const rel = normalizeSignedDegrees(targetBearing - heading);
  if (Math.abs(rel) < 1.0 || 180.0 - Math.abs(rel) < 1.0) return 0;
  return rel > 0 ? 1 : -1;
}

export function crossTrackDistanceMeters(
  a: GeoCoord,
  b: GeoCoord,
  p: GeoCoord
): number {
  const d13 = distanceMeters(a, p) / EARTH_RADIUS_M;
  const theta13 = toRad(bearingDegrees(a, p));
  const theta12 = toRad(bearingDegrees(a, b));
  const dxt = Math.asin(Math.sin(d13) * Math.sin(theta13 - theta12));
  return Math.abs(dxt * EARTH_RADIUS_M);
}

export function midpoint(a: GeoCoord, b: GeoCoord): GeoCoord {
  return {lat: (a.lat + b.lat) / 2, lng: (a.lng + b.lng) / 2};
}

const METERS_PER_DEG_LAT = 110540;
const METERS_PER_DEG_LNG = 111320;

export interface SegmentProjection {
  /** Distance to the closest point ON the segment (not its infinite line). */
  distanceMeters: number;
  /** >0: point is LEFT of the direction of travel, <0: RIGHT. */
  cross: number;
}

/** Port of the Dart `RouteMath.projectOnSegment` (planar approximation). */
export function projectOnSegment(
  p: GeoCoord,
  a: GeoCoord,
  b: GeoCoord
): SegmentProjection {
  const cosLat = Math.cos((a.lat * Math.PI) / 180);
  const px = (p.lng - a.lng) * cosLat * METERS_PER_DEG_LNG;
  const py = (p.lat - a.lat) * METERS_PER_DEG_LAT;
  const bx = (b.lng - a.lng) * cosLat * METERS_PER_DEG_LNG;
  const by = (b.lat - a.lat) * METERS_PER_DEG_LAT;
  const len2 = bx * bx + by * by;
  const t = len2 === 0 ? 0 : Math.min(1, Math.max(0, (px * bx + py * by) / len2));
  const dx = px - bx * t;
  const dy = py - by * t;
  return {distanceMeters: Math.sqrt(dx * dx + dy * dy), cross: bx * py - by * px};
}
