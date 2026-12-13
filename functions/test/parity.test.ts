/**
 * Dart <-> TypeScript parity.
 *
 * The Dart engine (lib/engine) is the reference. test/fixtures/engine_parity.json
 * is generated from it by tool/gen_parity_fixtures.dart. The Cloud Function
 * engine must reproduce every number and sentence, so the app gives the same
 * answer whichever engine produces it.
 */
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import {describe, it} from 'node:test';

import {recommend} from '../src/engines/seatEngine';
import {sunPosition} from '../src/engines/sunCalc';
import {ENGINE, GeoCoord, WeatherPoint} from '../src/models/types';
import {selectForecast} from '../src/services/openWeatherService';
import {pointsByDistance, sampleRoute} from '../src/utils/route';

const fixtures = JSON.parse(
  fs.readFileSync(path.join(process.cwd(), 'test/fixtures/engine_parity.json'), 'utf8')
);

function near(actual: number, expected: number, tolerance: number, label: string) {
  assert.ok(
    Math.abs(actual - expected) <= tolerance,
    `${label}: got ${actual}, expected ${expected} (tolerance ${tolerance})`
  );
}

describe('shared constants', () => {
  it('uses the same ambiguity threshold', () => {
    assert.equal(ENGINE.sideAmbiguityMeters, fixtures.constants.sideAmbiguityMeters);
  });
});

describe('sun position parity', () => {
  for (const c of fixtures.sun as Array<{
    timeIso: string;
    coord: GeoCoord;
    azimuth: number;
    altitude: number;
  }>) {
    it(`${c.timeIso} @ ${c.coord.lat},${c.coord.lng}`, () => {
      const p = sunPosition(new Date(c.timeIso + (c.timeIso.endsWith('Z') ? '' : 'Z')), c.coord);
      near(p.altitudeDegrees, c.altitude, 1e-6, 'altitude');
      near(p.azimuthDegrees, c.azimuth, 1e-6, 'azimuth');
    });
  }
});

describe('distance-based sampling parity', () => {
  (fixtures.sampling as Array<{
    polyline: GeoCoord[];
    count: number;
    points: Array<{fraction: number; point: GeoCoord}>;
  }>).forEach((c, i) => {
    it(`polyline ${i}`, () => {
      const got = pointsByDistance(c.polyline, c.count);
      assert.equal(got.length, c.points.length);
      got.forEach((g, k) => {
        near(g.fraction, c.points[k].fraction, 1e-12, 'fraction');
        near(g.point.lat, c.points[k].point.lat, 1e-9, 'lat');
        near(g.point.lng, c.points[k].point.lng, 1e-9, 'lng');
      });
    });
  });
});

describe('forecast selection parity', () => {
  for (const c of fixtures.forecast as Array<{
    targetIso: string;
    expected: null | {
      temperatureC: number;
      cloudPercent: number;
      condition: string;
      rainMmPerHour: number;
      forecastAt: string;
    };
  }>) {
    it(c.targetIso, () => {
      const target = new Date(c.targetIso.endsWith('Z') ? c.targetIso : c.targetIso + 'Z');
      const got = selectForecast(fixtures.forecastJson, target);
      if (c.expected === null) {
        assert.equal(got, null);
        return;
      }
      assert.ok(got);
      assert.equal(got.temperatureC, c.expected.temperatureC);
      assert.equal(got.cloudPercent, c.expected.cloudPercent);
      assert.equal(got.condition, c.expected.condition);
      near(got.rainMmPerHour, c.expected.rainMmPerHour, 1e-12, 'rain');
      assert.equal(got.forecastAt, c.expected.forecastAt.replace(/Z$/, '.000Z').replace('.000.000Z', '.000Z'));
    });
  }
});

interface EngineCase {
  name: string;
  input: {
    polyline: GeoCoord[];
    distanceMeters: number;
    durationSeconds: number;
    departureIso: string;
    weather: WeatherPoint[];
    attractions: Parameters<typeof recommend>[0]['attractions'];
    preferShade: boolean;
  };
  segments: Array<{
    start: GeoCoord;
    end: GeoCoord;
    headingDegrees: number;
    lengthMeters: number;
    cumulativeSeconds: number;
  }>;
  expected: {
    recommendedSide: string;
    confidence: number;
    leftScores: Record<string, number>;
    rightScores: Record<string, number>;
    sunOnRightFraction: number;
    crowdLevel: number;
    etaSeconds: number;
    headline: string;
    reasons: string[];
    attractions: Array<{name: string; side: string; distanceFromRouteMeters: number; prominence: number}>;
  };
}

describe('route sampling and engine parity', () => {
  for (const c of fixtures.engine as EngineCase[]) {
    describe(c.name, () => {
      const route = {
        polyline: c.input.polyline,
        distanceMeters: c.input.distanceMeters,
        durationSeconds: c.input.durationSeconds,
      };
      const segments = sampleRoute(route);

      it('samples the route into identical segments', () => {
        assert.equal(segments.length, c.segments.length);
        segments.forEach((s, i) => {
          const e = c.segments[i];
          near(s.start.lat, e.start.lat, 1e-9, `seg ${i} start.lat`);
          near(s.end.lng, e.end.lng, 1e-9, `seg ${i} end.lng`);
          near(s.headingDegrees, e.headingDegrees, 1e-6, `seg ${i} heading`);
          near(s.lengthMeters, e.lengthMeters, 1e-4, `seg ${i} length`);
          near(s.cumulativeSeconds, e.cumulativeSeconds, 1e-6, `seg ${i} seconds`);
        });
      });

      it('produces the same recommendation', () => {
        const rec = recommend({
          segments,
          departure: new Date(c.input.departureIso),
          weatherSamples: c.input.weather,
          attractions: c.input.attractions,
          distanceMeters: c.input.distanceMeters,
          durationSeconds: c.input.durationSeconds,
          preferShade: c.input.preferShade,
        });
        const e = c.expected;
        assert.equal(rec.recommendedSide, e.recommendedSide);
        near(rec.confidence, e.confidence, 1e-6, 'confidence');
        for (const k of ['comfort', 'scenic', 'weather', 'total']) {
          near(
            (rec.leftScores as unknown as Record<string, number>)[k],
            e.leftScores[k],
            1e-6,
            `left.${k}`
          );
          near(
            (rec.rightScores as unknown as Record<string, number>)[k],
            e.rightScores[k],
            1e-6,
            `right.${k}`
          );
        }
        near(rec.sunOnRightFraction, e.sunOnRightFraction, 1e-9, 'sunOnRightFraction');
        near(rec.crowdLevel, e.crowdLevel, 1e-9, 'crowdLevel');
        near(rec.etaSeconds, e.etaSeconds, 1e-6, 'etaSeconds');
        assert.equal(rec.headline, e.headline);
        assert.deepEqual(rec.reasons, e.reasons);

        assert.equal(rec.attractions.length, e.attractions.length);
        rec.attractions.forEach((a, i) => {
          assert.equal(a.name, e.attractions[i].name);
          assert.equal(a.side, e.attractions[i].side);
          near(a.distanceFromRouteMeters, e.attractions[i].distanceFromRouteMeters, 1e-3, `${a.name} distance`);
        });
      });
    });
  }
});
