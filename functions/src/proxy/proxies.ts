import {ENGINE} from '../models/types';
import {ValidationError, parseCoordinates} from '../community/validation';
import {buildOrsUrl} from '../services/openRouteService';
import {buildWeatherUrl} from '../services/openWeatherService';

/**
 * Server-side proxies for third-party APIs. The app never holds these keys:
 * it calls a Cloud Function (signed-in users with App Check only, rate
 * limited), which adds the key and forwards a validated request. Errors never
 * include the key or the upstream URL.
 */

export class UpstreamError extends Error {
  constructor(message: string, public readonly status?: number) {
    super(message);
    this.name = 'UpstreamError';
  }
}

function obj(data: unknown): Record<string, unknown> {
  if (typeof data !== 'object' || data === null || Array.isArray(data)) {
    throw new ValidationError('Request must be an object.');
  }
  return data as Record<string, unknown>;
}

// --- Routing -----------------------------------------------------------------

export interface OrsRequest {
  origin: {lat: number; lng: number};
  destination: {lat: number; lng: number};
  profile: string;
}

export function validateOrsRequest(data: unknown): OrsRequest {
  const d = obj(data);
  const o = obj(d.origin);
  const t = obj(d.destination);
  const profile = d.profile === undefined ? 'driving-car' : d.profile;
  if (profile !== 'driving-car') throw new ValidationError('Unsupported profile.');
  return {
    origin: parseCoordinates(o.lat, o.lng),
    destination: parseCoordinates(t.lat, t.lng),
    profile,
  };
}

export async function fetchOrsRoute(
  apiKey: string,
  req: OrsRequest,
  fetchFn: typeof fetch = fetch
): Promise<unknown> {
  const response = await fetchFn(buildOrsUrl(req.profile), {
    method: 'POST',
    headers: {
      Authorization: apiKey,
      'Content-Type': 'application/json',
      Accept: 'application/json, application/geo+json',
      'User-Agent': ENGINE.httpUserAgent,
    },
    body: JSON.stringify({
      coordinates: [
        [req.origin.lng, req.origin.lat],
        [req.destination.lng, req.destination.lat],
      ],
      instructions: false,
      elevation: false,
    }),
  });
  if (!response.ok) throw new UpstreamError('Routing failed', response.status);
  const json = (await response.json()) as {features?: unknown[]};
  const feature = json.features?.[0];
  if (!feature) throw new UpstreamError('Routing returned no route');
  // Only the first route: keeps the answer small.
  return {type: 'FeatureCollection', features: [feature]};
}

// --- Weather -----------------------------------------------------------------

export interface WeatherRequest {
  lat: number;
  lng: number;
  mode: 'current' | 'forecast';
}

export function validateWeatherRequest(data: unknown): WeatherRequest {
  const d = obj(data);
  const {lat, lng} = parseCoordinates(d.lat, d.lng);
  const mode = d.mode ?? 'current';
  if (mode !== 'current' && mode !== 'forecast') {
    throw new ValidationError('mode must be current or forecast.');
  }
  return {lat, lng, mode};
}

export async function fetchWeather(
  apiKey: string,
  req: WeatherRequest,
  fetchFn: typeof fetch = fetch
): Promise<unknown> {
  const url = buildWeatherUrl(
    req.mode === 'forecast' ? 'forecast' : 'weather',
    {lat: req.lat, lng: req.lng},
    apiKey
  );
  const response = await fetchFn(url, {headers: {'User-Agent': ENGINE.httpUserAgent}});
  if (!response.ok) throw new UpstreamError('Weather failed', response.status);
  return response.json();
}

// --- Cell towers ---------------------------------------------------------------

export interface TowerRequest {
  lat: number;
  lng: number;
  halfSide: number;
}

export function validateTowerRequest(data: unknown): TowerRequest {
  const d = obj(data);
  const {lat, lng} = parseCoordinates(d.lat, d.lng);
  const half = d.halfSide === undefined ? 0.05 : d.halfSide;
  if (typeof half !== 'number' || !(half >= 0.01 && half <= 0.2)) {
    throw new ValidationError('halfSide must be between 0.01 and 0.2.');
  }
  return {lat, lng, halfSide: half};
}

export function buildOpenCellIdUrl(apiKey: string, req: TowerRequest): string {
  const h = req.halfSide;
  const bbox = [req.lat - h, req.lng - h, req.lat + h, req.lng + h]
    .map((v) => v.toFixed(5))
    .join(',');
  return (
    'https://opencellid.org/cell/getInAreaSize' +
    `?key=${encodeURIComponent(apiKey)}&BBOX=${bbox}&format=json`
  );
}

export async function fetchTowerCount(
  apiKey: string,
  req: TowerRequest,
  fetchFn: typeof fetch = fetch
): Promise<{count: number}> {
  const response = await fetchFn(buildOpenCellIdUrl(apiKey, req), {
    headers: {'User-Agent': ENGINE.httpUserAgent},
  });
  if (!response.ok) throw new UpstreamError('Tower lookup failed', response.status);
  const json = (await response.json()) as {count?: unknown};
  if (typeof json.count !== 'number') {
    throw new UpstreamError('Tower lookup returned an unexpected answer');
  }
  return {count: json.count};
}
