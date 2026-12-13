import assert from 'node:assert/strict';
import {describe, it} from 'node:test';

import {ValidationError} from '../src/community/validation';
import {
  buildOpenCellIdUrl,
  fetchOrsRoute,
  fetchTowerCount,
  UpstreamError,
  validateOrsRequest,
  validateTowerRequest,
  validateWeatherRequest,
} from '../src/proxy/proxies';
import {buildOrsUrl} from '../src/services/openRouteService';
import {
  buildWeatherUrl,
  lookupFor,
  selectForecast,
  weatherFor,
} from '../src/services/openWeatherService';

const jsonResponse = (body: unknown, ok = true, status = 200) =>
  ({ok, status, json: async () => body}) as unknown as Response;

describe('OpenRouteService URL', () => {
  it('has the /v2/directions path exactly once (regression)', () => {
    const url = buildOrsUrl();
    assert.equal(url, 'https://api.heigit.org/openrouteservice/v2/directions/driving-car/geojson');
    assert.equal(url.split('/v2/directions').length - 1, 1);
    assert.ok(!url.includes('//v2'));
    assert.ok(!url.includes('directions//'));
  });

  it('only allows known profiles', () => {
    assert.throws(() => buildOrsUrl('../../admin'));
  });
});

describe('routing proxy', () => {
  const req = validateOrsRequest({
    origin: {lat: 12.9, lng: 77.5},
    destination: {lat: 12.3, lng: 76.6},
  });

  it('validates input', () => {
    assert.equal(req.profile, 'driving-car');
    assert.throws(() => validateOrsRequest({origin: {lat: 1, lng: 1}}), ValidationError);
    assert.throws(() => validateOrsRequest({origin: {lat: 999, lng: 1}, destination: {lat: 1, lng: 1}}), ValidationError);
    assert.throws(
      () => validateOrsRequest({origin: {lat: 1, lng: 1}, destination: {lat: 2, lng: 2}, profile: 'foot-walking'}),
      ValidationError
    );
  });

  it('adds the key server-side and returns only the first route', async () => {
    let seen: {url?: string; headers?: Record<string, string>; body?: string} = {};
    const fakeFetch = (async (url: string, init: RequestInit) => {
      seen = {url, headers: init.headers as Record<string, string>, body: init.body as string};
      return jsonResponse({features: [{id: 'a'}, {id: 'b'}]});
    }) as unknown as typeof fetch;
    const out = (await fetchOrsRoute('SECRET-KEY', req, fakeFetch)) as {features: unknown[]};
    assert.equal(seen.headers?.Authorization, 'SECRET-KEY');
    assert.equal(out.features.length, 1);
    assert.deepEqual(JSON.parse(seen.body!).coordinates, [[77.5, 12.9], [76.6, 12.3]]);
  });

  it('never leaks the key in an error', async () => {
    const failing = (async () => jsonResponse({}, false, 401)) as unknown as typeof fetch;
    await assert.rejects(
      () => fetchOrsRoute('SECRET-KEY', req, failing),
      (e: Error) => e instanceof UpstreamError && !e.message.includes('SECRET-KEY')
    );
  });
});

describe('tower proxy', () => {
  it('builds the OpenCelliD URL with the right box order', () => {
    const url = buildOpenCellIdUrl('K', {lat: 10, lng: 20, halfSide: 0.05});
    assert.ok(url.startsWith('https://opencellid.org/cell/getInAreaSize?key=K&BBOX='));
    assert.ok(url.includes('BBOX=9.95000,19.95000,10.05000,20.05000'));
    assert.ok(url.endsWith('&format=json'));
  });

  it('validates the box size and returns the count', async () => {
    assert.throws(() => validateTowerRequest({lat: 1, lng: 1, halfSide: 5}), ValidationError);
    const fake = (async () => jsonResponse({count: 12})) as unknown as typeof fetch;
    assert.deepEqual(await fetchTowerCount('K', validateTowerRequest({lat: 1, lng: 1}), fake), {count: 12});
    const bad = (async () => jsonResponse({error: 'Invalid token'})) as unknown as typeof fetch;
    await assert.rejects(() => fetchTowerCount('K', validateTowerRequest({lat: 1, lng: 1}), bad), UpstreamError);
  });
});

describe('weather', () => {
  const now = new Date('2026-01-01T12:00:00Z');

  it('chooses live, forecast or nothing by lead time', () => {
    assert.equal(lookupFor(now, new Date('2026-01-01T12:30:00Z')), 'current');
    assert.equal(lookupFor(now, new Date('2025-12-31T00:00:00Z')), 'current');
    assert.equal(lookupFor(now, new Date('2026-01-01T22:00:00Z')), 'forecast');
    assert.equal(lookupFor(now, new Date('2026-01-07T12:00:00Z')), 'unavailable');
  });

  const slot = (iso: string, temp: number, rain3h?: number) => ({
    dt: Date.parse(iso) / 1000,
    main: {temp},
    clouds: {all: 20},
    weather: [{main: rain3h ? 'Rain' : 'Clear', description: 'x', icon: '01d'}],
    ...(rain3h ? {rain: {'3h': rain3h}} : {}),
  });

  it('selects the nearest forecast slot, or null when none is near', () => {
    const json = {list: [slot('2026-01-02T00:00:00Z', 10), slot('2026-01-02T03:00:00Z', 12), slot('2026-01-02T06:00:00Z', 14, 6)]};
    const w = selectForecast(json, new Date('2026-01-02T05:10:00Z'))!;
    assert.equal(w.temperatureC, 14);
    assert.equal(w.rainMmPerHour, 2);
    assert.equal(w.source, 'forecast');
    assert.equal(w.forecastAt, '2026-01-02T06:00:00.000Z');
    assert.equal(selectForecast(json, new Date('2026-01-05T00:00:00Z')), null);
    assert.equal(selectForecast({list: []}, new Date()), null);
    assert.equal(selectForecast({oops: 1}, new Date()), null);
  });

  it('weatherFor never calls the API beyond the forecast horizon', async () => {
    let calls = 0;
    const fake = (async () => {
      calls++;
      return jsonResponse({});
    }) as unknown as typeof fetch;
    const w = await weatherFor('K', {lat: 1, lng: 1}, new Date('2026-01-09T00:00:00Z'), now, fake);
    assert.equal(w, null);
    assert.equal(calls, 0);
  });

  it('builds the correct OpenWeather URLs', () => {
    assert.ok(buildWeatherUrl('forecast', {lat: 1, lng: 2}, 'K').includes('/data/2.5/forecast?lat=1&lon=2'));
    assert.ok(buildWeatherUrl('weather', {lat: 1, lng: 2}, 'K').includes('/data/2.5/weather?'));
  });

  it('validates the weather proxy request', () => {
    assert.equal(validateWeatherRequest({lat: 1, lng: 2}).mode, 'current');
    assert.throws(() => validateWeatherRequest({lat: 1, lng: 2, mode: 'hourly'}), ValidationError);
  });
});
