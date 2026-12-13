import {ENGINE, GeoCoord, RouteData} from '../models/types';

/** Base URL WITHOUT the `/v2/directions` suffix (it is added once, below). */
export const ORS_BASE = 'https://api.heigit.org/openrouteservice';

const ALLOWED_PROFILES = new Set(['driving-car']);

/** Builds the Directions GeoJSON URL. Exported so a test can pin it down. */
export function buildOrsUrl(profile = 'driving-car'): string {
  if (!ALLOWED_PROFILES.has(profile)) {
    throw new Error(`Unsupported routing profile: ${profile}`);
  }
  return `${ORS_BASE}/v2/directions/${profile}/geojson`;
}

/** Fetches a driving route from OpenRouteService (GeoJSON endpoint). */
export async function getRoute(
  apiKey: string,
  origin: GeoCoord,
  destination: GeoCoord,
  profile = 'driving-car',
  fetchFn: typeof fetch = fetch
): Promise<RouteData> {
  const response = await fetchFn(
    buildOrsUrl(profile),
    {
      method: 'POST',
      headers: {
        Authorization: apiKey,
        'Content-Type': 'application/json; charset=utf-8',
        'User-Agent': ENGINE.httpUserAgent,
      },
      body: JSON.stringify({
        coordinates: [
          [origin.lng, origin.lat],
          [destination.lng, destination.lat],
        ],
        instructions: false,
        elevation: false,
      }),
    }
  );

  if (!response.ok) {
    const text = await response.text();
    throw new Error(`OpenRouteService HTTP ${response.status}: ${text.slice(0, 180)}`);
  }

  const json = (await response.json()) as OrsResponse;
  const feature = json.features?.[0];
  if (!feature) throw new Error('OpenRouteService returned no route.');

  const polyline: GeoCoord[] = feature.geometry.coordinates.map(
    ([lng, lat]) => ({lat, lng})
  );
  return {
    polyline,
    distanceMeters: feature.properties.summary.distance,
    durationSeconds: feature.properties.summary.duration,
  };
}

interface OrsResponse {
  features?: Array<{
    geometry: {coordinates: [number, number][]};
    properties: {summary: {distance: number; duration: number}};
  }>;
}
