import {ENGINE, GeoCoord, WeatherPoint} from '../models/types';

const OW_BASE = 'https://api.openweathermap.org/data/2.5';

export type WeatherLookup = 'current' | 'forecast' | 'unavailable';

/** Within this lead time a live observation is representative. */
export const CURRENT_WINDOW_MS = 90 * 60 * 1000;
/** The free 5-day forecast covers roughly this far ahead. */
export const FORECAST_HORIZON_MS = (4 * 24 + 21) * 3600 * 1000;
/** Forecast slots are 3 hours apart. */
export const MAX_SLOT_GAP_MS = 3 * 3600 * 1000;

/** Port of the Dart `ForecastSelector.lookupFor`. */
export function lookupFor(now: Date, target: Date): WeatherLookup {
  const lead = target.getTime() - now.getTime();
  if (lead <= CURRENT_WINDOW_MS) return 'current';
  if (lead <= FORECAST_HORIZON_MS) return 'forecast';
  return 'unavailable';
}

interface OwSlot {
  dt?: number;
  main?: {temp?: number};
  clouds?: {all?: number};
  weather?: Array<{main?: string; description?: string; icon?: string}>;
  rain?: {'1h'?: number; '3h'?: number};
}

/** Port of the Dart `ForecastSelector.pick`: nearest slot, or null. */
export function selectForecast(json: unknown, target: Date): WeatherPoint | null {
  const list = (json as {list?: unknown})?.list;
  if (!Array.isArray(list)) return null;
  let best: OwSlot | null = null;
  let bestTime = 0;
  let bestGap = Number.POSITIVE_INFINITY;
  for (const entry of list as OwSlot[]) {
    if (typeof entry?.dt !== 'number') continue;
    const t = entry.dt * 1000;
    const gap = Math.abs(t - target.getTime());
    if (gap < bestGap) {
      best = entry;
      bestTime = t;
      bestGap = gap;
    }
  }
  if (!best || bestGap > MAX_SLOT_GAP_MS) return null;
  const w = best.weather?.[0];
  return {
    temperatureC: best.main?.temp ?? 0,
    cloudPercent: best.clouds?.all ?? 0,
    condition: w?.main ?? 'Unknown',
    description: w?.description ?? '',
    icon: w?.icon ?? '01d',
    rainMmPerHour: (best.rain?.['3h'] ?? 0) / 3,
    source: 'forecast',
    forecastAt: new Date(bestTime).toISOString(),
  };
}

export function buildWeatherUrl(
  kind: 'weather' | 'forecast',
  coord: GeoCoord,
  apiKey: string
): string {
  return (
    `${OW_BASE}/${kind}?lat=${coord.lat}&lon=${coord.lng}` +
    `&units=metric&appid=${apiKey}`
  );
}

async function getJson(
  url: string,
  fetchFn: typeof fetch
): Promise<Record<string, unknown>> {
  const response = await fetchFn(url, {
    headers: {'User-Agent': ENGINE.httpUserAgent},
  });
  if (!response.ok) throw new Error(`OpenWeather HTTP ${response.status}`);
  return (await response.json()) as Record<string, unknown>;
}

/** Current weather at a single point. */
export async function currentWeather(
  apiKey: string,
  coord: GeoCoord,
  fetchFn: typeof fetch = fetch
): Promise<WeatherPoint> {
  const json = (await getJson(
    buildWeatherUrl('weather', coord, apiKey),
    fetchFn
  )) as OwCurrent;
  const weather = json.weather?.[0];
  return {
    temperatureC: json.main?.temp ?? 0,
    cloudPercent: json.clouds?.all ?? 0,
    condition: weather?.main ?? 'Unknown',
    description: weather?.description ?? '',
    icon: weather?.icon ?? '01d',
    rainMmPerHour: json.rain?.['1h'] ?? 0,
    source: 'current',
    forecastAt: null,
  };
}

/**
 * Weather for the moment the bus reaches [coord]: a live observation for the
 * near future, the 3-hourly forecast for later, and null (never a guess) when
 * the time is beyond the forecast horizon.
 */
export async function weatherFor(
  apiKey: string,
  coord: GeoCoord,
  target: Date,
  now: Date = new Date(),
  fetchFn: typeof fetch = fetch
): Promise<WeatherPoint | null> {
  switch (lookupFor(now, target)) {
    case 'current':
      return currentWeather(apiKey, coord, fetchFn);
    case 'forecast':
      return selectForecast(
        await getJson(buildWeatherUrl('forecast', coord, apiKey), fetchFn),
        target
      );
    default:
      return null;
  }
}

interface OwCurrent {
  weather?: Array<{main: string; description: string; icon: string}>;
  main?: {temp: number};
  clouds?: {all: number};
  rain?: {'1h'?: number};
}
