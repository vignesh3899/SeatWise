import {ENGINE, GeoCoord, RouteData, RouteSegment} from '../models/types';
import {bearingDegrees, distanceMeters, midpoint} from './geo';

/** Merges polyline vertices into ~evenly-sized segments (mirrors Dart). */
export function sampleRoute(route: RouteData): RouteSegment[] {
  const points = route.polyline;
  if (points.length < 2) return [];

  const avgSpeed =
    route.durationSeconds > 0
      ? route.distanceMeters / route.durationSeconds
      : 12.0;

  const segments: RouteSegment[] = [];
  let anchor = points[0];
  let accumulated = 0.0;
  let travelled = 0.0;

  for (let i = 1; i < points.length; i++) {
    const current = points[i];
    const step = distanceMeters(points[i - 1], current);
    accumulated += step;
    travelled += step;

    const isLast = i === points.length - 1;
    if (accumulated >= ENGINE.segmentSampleMeters || isLast) {
      const midTravelled = travelled - accumulated / 2;
      segments.push({
        start: anchor,
        end: current,
        midpoint: midpoint(anchor, current),
        headingDegrees: bearingDegrees(anchor, current),
        lengthMeters: accumulated,
        cumulativeSeconds: avgSpeed > 0 ? midTravelled / avgSpeed : 0,
      });
      anchor = current;
      accumulated = 0.0;
    }
  }
  return segments;
}

export interface BBox {
  south: number;
  west: number;
  north: number;
  east: number;
}

export function boundingBox(points: GeoCoord[], padMeters = 1500): BBox {
  let south = points[0].lat;
  let north = points[0].lat;
  let west = points[0].lng;
  let east = points[0].lng;
  for (const p of points) {
    south = Math.min(south, p.lat);
    north = Math.max(north, p.lat);
    west = Math.min(west, p.lng);
    east = Math.max(east, p.lng);
  }
  const padLat = padMeters / 111000.0;
  const midLatRad = ((south + north) / 2) * (Math.PI / 180.0);
  const cosLat = Math.max(0.05, Math.abs(Math.cos(midLatRad)));
  const padLng = padMeters / (111000.0 * cosLat);
  return {
    south: south - padLat,
    west: west - padLng,
    north: north + padLat,
    east: east + padLng,
  };
}

/** Evenly spaced sample coordinates along a polyline (including both ends). */
export function samplePoints(polyline: GeoCoord[], count: number): GeoCoord[] {
  if (polyline.length <= count) return polyline;
  const result: GeoCoord[] = [];
  for (let i = 0; i < count; i++) {
    const idx = Math.round(((polyline.length - 1) * i) / (count - 1));
    result.push(polyline[idx]);
  }
  return result;
}

/** A point on the route and how far along (0..1 by distance) it is. */
export interface RoutePointAt {
  point: GeoCoord;
  fraction: number;
}

/**
 * `count` points evenly spaced by DISTANCE (both ends included), each with its
 * fraction of the route. Mirrors Dart's `RouteMath.pointAtDistance`.
 */
export function pointsByDistance(polyline: GeoCoord[], count: number): RoutePointAt[] {
  if (polyline.length < 2 || count < 2) {
    return polyline.length ? [{point: polyline[0], fraction: 0}] : [];
  }
  const cum: number[] = [0];
  for (let i = 1; i < polyline.length; i++) {
    cum.push(cum[i - 1] + distanceMeters(polyline[i - 1], polyline[i]));
  }
  const total = cum[cum.length - 1];
  const out: RoutePointAt[] = [];
  for (let k = 0; k < count; k++) {
    const fraction = k / (count - 1);
    const d = total * fraction;
    let point: GeoCoord;
    if (d <= 0) {
      point = polyline[0];
    } else if (d >= total) {
      point = polyline[polyline.length - 1];
    } else {
      let lo = 0;
      let hi = cum.length - 1;
      while (hi - lo > 1) {
        const mid = (lo + hi) >> 1;
        if (cum[mid] <= d) lo = mid;
        else hi = mid;
      }
      const seg = cum[hi] - cum[lo];
      const t = seg === 0 ? 0 : (d - cum[lo]) / seg;
      point = {
        lat: polyline[lo].lat + (polyline[hi].lat - polyline[lo].lat) * t,
        lng: polyline[lo].lng + (polyline[hi].lng - polyline[lo].lng) * t,
      };
    }
    out.push({point, fraction});
  }
  return out;
}
