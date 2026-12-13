import {
  Attraction,
  ENGINE,
  RouteSegment,
  SeatRecommendation,
  SeatSide,
  SideScores,
  WeatherPoint,
} from '../models/types';
import {
  normalizeSignedDegrees,
  projectOnSegment,
  sideOfHeading,
} from '../utils/geo';
import {sunPosition} from './sunCalc';

export interface EngineInput {
  segments: RouteSegment[];
  departure: Date;
  weatherSamples: WeatherPoint[];
  attractions: Attraction[];
  distanceMeters: number;
  durationSeconds: number;
  preferShade: boolean;
}

const clamp = (v: number, lo: number, hi: number): number =>
  Math.max(lo, Math.min(hi, v));

const clearness = (w: WeatherPoint): number =>
  clamp(1.0 - w.cloudPercent / 100.0, 0, 1);

const isRaining = (w: WeatherPoint): boolean =>
  w.condition.toLowerCase().includes('rain') || w.rainMmPerHour > 0;

/** Server-side twin of the Dart `SeatEngine`. Deterministic and pure. */
export function recommend(input: EngineInput): SeatRecommendation {
  const {segments} = input;
  if (segments.length === 0) {
    return neutral(input, 'We could not read the route geometry.');
  }

  // 1. Sun / shade load per side.
  let leftSunLoad = 0;
  let rightSunLoad = 0;
  let daylightWeight = 0;
  let totalWeight = 0;
  let sunOnRightWeight = 0;

  segments.forEach((seg, index) => {
    const weight = Math.max(seg.lengthMeters, 1.0);
    totalWeight += weight;

    const time = new Date(
      input.departure.getTime() + seg.cumulativeSeconds * 1000
    );
    const sun = sunPosition(time, seg.midpoint);
    if (sun.altitudeDegrees <= 0) return;

    const weather = weatherForSegment(input, index, segments.length);
    const sky = weather ? clearness(weather) : 0.8;

    const altRad = (sun.altitudeDegrees * Math.PI) / 180.0;
    const illumination = Math.max(0, Math.sin(altRad));
    const laterality = Math.abs(Math.cos(altRad));
    const rel = normalizeSignedDegrees(sun.azimuthDegrees - seg.headingDegrees);
    const perpendicular = Math.abs(Math.sin((rel * Math.PI) / 180.0));

    const load =
      weight * illumination * (0.35 + 0.65 * laterality) * perpendicular * sky;
    daylightWeight += weight * illumination;

    const side = sideOfHeading(seg.headingDegrees, sun.azimuthDegrees);
    if (side > 0) {
      rightSunLoad += load;
      sunOnRightWeight += weight;
    } else if (side < 0) {
      leftSunLoad += load;
    }
  });

  const sunOnRightFraction =
    totalWeight > 0 ? sunOnRightWeight / totalWeight : 0.5;
  const totalLoad = leftSunLoad + rightSunLoad;
  const isDaylightTrip = daylightWeight > totalWeight * 0.05;

  let comfortLeft: number;
  let comfortRight: number;
  if (totalLoad < 1e-6) {
    comfortLeft = 50;
    comfortRight = 50;
  } else {
    const rightShare = rightSunLoad / totalLoad;
    const leftShare = leftSunLoad / totalLoad;
    if (input.preferShade) {
      comfortLeft = 100 * rightShare;
      comfortRight = 100 * leftShare;
    } else {
      comfortLeft = 100 * leftShare;
      comfortRight = 100 * rightShare;
    }
  }

  // 2. Scenic score per side.
  const sided = assignSides(input.attractions, segments);
  let scenicLeftRaw = 0;
  let scenicRightRaw = 0;
  for (const a of sided) {
    const proximity = clamp(
      1.0 - a.distanceFromRouteMeters / ENGINE.attractionSearchRadiusMeters,
      0,
      1
    );
    const value = (a.prominence ?? 2.5) * (0.4 + 0.6 * proximity);
    if (a.side === 'left') scenicLeftRaw += value;
    else if (a.side === 'right') scenicRightRaw += value;
  }
  const scenicTotal = scenicLeftRaw + scenicRightRaw;
  const scenicLeft = scenicTotal < 1e-6 ? 50 : (100 * scenicLeftRaw) / scenicTotal;
  const scenicRight =
    scenicTotal < 1e-6 ? 50 : (100 * scenicRightRaw) / scenicTotal;

  // 3. Weather-driven comfort.
  const weatherPair = weatherScores(
    input,
    leftSunLoad <= rightSunLoad,
    isDaylightTrip
  );

  // 4. Blend.
  const left = makeSide(comfortLeft, scenicLeft, weatherPair.left);
  const right = makeSide(comfortRight, scenicRight, weatherPair.right);

  const gap = Math.abs(left.total - right.total);
  let side: SeatSide;
  if (gap < ENGINE.tieThreshold) side = 'either';
  else side = left.total > right.total ? 'left' : 'right';
  // Confidence reflects how far apart the sides are, relative to the better
  // one. Mirrors the Dart engine (lib/engine/seat_engine.dart) exactly.
  const maxScore = Math.max(left.total, right.total);
  const relativeGap = maxScore > 0 ? gap / maxScore : 0;
  const confidence = clamp(
    side === 'either' ? 0.1 + relativeGap * 0.4 : 0.5 + relativeGap * 0.5,
    0,
    1
  );

  const crowd = estimateCrowd(input.departure, input.distanceMeters);
  const reasons = buildReasons(
    side,
    input,
    left,
    right,
    sunOnRightFraction,
    isDaylightTrip,
    sided,
    crowd
  );

  return {
    recommendedSide: side,
    confidence,
    leftScores: left,
    rightScores: right,
    headline: headline(side),
    reasons,
    etaSeconds: input.durationSeconds,
    crowdLevel: crowd,
    sunOnRightFraction,
    attractions: sided,
    weatherSamples: input.weatherSamples,
  };
}

function makeSide(comfort: number, scenic: number, weather: number): SideScores {
  const total = clamp(
    ENGINE.weightComfort * comfort +
      ENGINE.weightScenic * scenic +
      ENGINE.weightWeather * weather,
    0,
    100
  );
  return {comfort, scenic, weather, total};
}

function weatherForSegment(
  input: EngineInput,
  index: number,
  segmentCount: number
): WeatherPoint | null {
  if (input.weatherSamples.length === 0) return null;
  const fraction = segmentCount > 1 ? index / (segmentCount - 1) : 0;
  const sampleIndex = Math.min(
    input.weatherSamples.length - 1,
    Math.max(0, Math.round(fraction * (input.weatherSamples.length - 1)))
  );
  return input.weatherSamples[sampleIndex];
}

function assignSides(
  attractions: Attraction[],
  segments: RouteSegment[]
): Attraction[] {
  const result: Attraction[] = [];
  for (const a of attractions) {
    let bestDistance = Number.POSITIVE_INFINITY;
    let bestCross = 0;
    // Distance to the nearest point ON a segment, not its infinite extension.
    for (const seg of segments) {
      const p = projectOnSegment(a.location, seg.start, seg.end);
      if (p.distanceMeters < bestDistance) {
        bestDistance = p.distanceMeters;
        bestCross = p.cross;
      }
    }
    if (bestDistance === Number.POSITIVE_INFINITY) continue;
    const side: SeatSide =
      bestDistance < ENGINE.sideAmbiguityMeters
        ? 'either'
        : bestCross > 0
          ? 'left'
          : bestCross < 0
            ? 'right'
            : 'either';
    result.push({...a, side, distanceFromRouteMeters: bestDistance});
  }
  result.sort((x, y) => (y.prominence ?? 0) - (x.prominence ?? 0));
  return result.filter(
    (a) => a.distanceFromRouteMeters <= ENGINE.attractionSearchRadiusMeters
  );
}

function weatherScores(
  input: EngineInput,
  leftIsShade: boolean,
  isDaylightTrip: boolean
): {left: number; right: number} {
  if (input.weatherSamples.length === 0 || !isDaylightTrip) {
    return {left: 50, right: 50};
  }
  const avgTemp =
    input.weatherSamples.reduce((s, w) => s + w.temperatureC, 0) /
    input.weatherSamples.length;
  const avgClearness =
    input.weatherSamples.reduce((s, w) => s + clearness(w), 0) /
    input.weatherSamples.length;

  const heatFactor = clamp((avgTemp - 22.0) / 13.0, 0, 1);
  const advantage = heatFactor * avgClearness * 25.0;
  const signed = input.preferShade ? advantage : -advantage;
  const shadeLeft = leftIsShade ? 50 + signed : 50 - signed;
  return {left: clamp(shadeLeft, 0, 100), right: clamp(100 - shadeLeft, 0, 100)};
}

function estimateCrowd(departure: Date, distanceMeters: number): number {
  const hour = departure.getHours();
  let base: number;
  if ((hour >= 7 && hour <= 10) || (hour >= 17 && hour <= 20)) base = 0.8;
  else if (hour >= 11 && hour <= 16) base = 0.5;
  else if (hour >= 21 || hour <= 5) base = 0.25;
  else base = 0.45;
  const lengthFactor = clamp(distanceMeters / 60000.0, 0, 0.15);
  return clamp(base + lengthFactor, 0, 1);
}

function crowdLabel(crowd: number): string {
  if (crowd < 0.34) return 'Light';
  if (crowd < 0.67) return 'Moderate';
  return 'Busy';
}

function formatDuration(seconds: number): string {
  const total = Math.round(seconds);
  const hours = Math.floor(total / 3600);
  const minutes = Math.floor((total % 3600) / 60);
  return hours <= 0 ? `${minutes}m` : `${hours}h ${minutes}m`;
}

function buildReasons(
  side: SeatSide,
  input: EngineInput,
  left: SideScores,
  right: SideScores,
  sunOnRightFraction: number,
  isDaylightTrip: boolean,
  attractions: Attraction[],
  crowd: number
): string[] {
  // Mirrors `_buildReasons` in lib/engine/seat_engine.dart sentence for
  // sentence (checked by test/parity.test.ts).
  const reasons: string[] = [];

  if (isDaylightTrip) {
    const rightSunPercent = sunOnRightFraction * 100;
    const leftSunPercent = (1.0 - sunOnRightFraction) * 100;
    if (Math.abs(rightSunPercent - leftSunPercent) >= 10) {
      const sunnySide = rightSunPercent > leftSunPercent ? 'right' : 'left';
      const shadeSide = sunnySide === 'right' ? 'left' : 'right';
      const sunnyPct = Math.max(rightSunPercent, leftSunPercent);
      reasons.push(
        `The sun is on the ${sunnySide} for about ${Math.round(sunnyPct)}% of ` +
          `the trip, so the ${shadeSide} side gets more shade.`
      );
    } else {
      reasons.push(
        'Sun exposure is fairly balanced between both sides of the route.'
      );
    }
  } else {
    reasons.push(
      'Most of this trip happens after sunset, so sun and shade have little ' +
        'effect on comfort.'
    );
  }

  const scoreGap = Math.abs(left.total - right.total);
  if (scoreGap < ENGINE.tieThreshold) {
    reasons.push(
      `Both sides score very similarly (${dartRound(left.total)} vs ` +
        `${dartRound(right.total)}), so there is no strong seating advantage.`
    );
  } else {
    const betterSide = left.total > right.total ? 'left' : 'right';
    reasons.push(
      `The ${betterSide} side has the stronger overall score ` +
        `(${dartRound(Math.max(left.total, right.total))} vs ` +
        `${dartRound(Math.min(left.total, right.total))}).`
    );
  }

  const scenicDifference = Math.abs(left.scenic - right.scenic);
  if (scenicDifference >= 8) {
    const scenicSide = left.scenic > right.scenic ? 'left' : 'right';
    const picks = attractions.filter((a) => a.side === scenicSide).slice(0, 3);
    if (picks.length > 0) {
      reasons.push(
        `The ${scenicSide} side has better nearby views, including ` +
          `${picks.map((a) => a.name).join(', ')}.`
      );
    } else {
      reasons.push(`The ${scenicSide} side has a stronger scenic score.`);
    }
  } else if (attractions.length === 0) {
    reasons.push('No standout landmarks were found close to this route.');
  } else {
    reasons.push('Scenic opportunities are fairly balanced between both sides.');
  }

  if (input.weatherSamples.length > 0) {
    const w = input.weatherSamples[0];
    const temp = `${dartRound(w.temperatureC)}°C`;
    if (isRaining(w)) {
      reasons.push(
        `Rain is likely along the way (${w.description}); expect similar ` +
          'conditions on both sides.'
      );
    } else if (w.temperatureC >= 30) {
      reasons.push(`It is hot (~${temp}), so shade has a stronger comfort benefit.`);
    } else if (w.temperatureC >= 26) {
      reasons.push(
        `Conditions are warm (~${temp}), so shaded areas may feel more comfortable.`
      );
    } else {
      reasons.push(
        `Weather looks ${w.description === '' ? w.condition.toLowerCase() : w.description} (~${temp}).`
      );
    }
  }

  reasons.push(
    `Estimated travel time is ${formatDuration(input.durationSeconds)} ` +
      '(typical driving time, not live traffic). ' +
      `Crowds are typically ${crowdLabel(crowd).toLowerCase()} at this time of day ` +
      '(a rough rule of thumb, not live data).'
  );

  if (side === 'either') {
    reasons.push(
      'The two sides are very close overall, so choose whichever seat you prefer.'
    );
  }
  return reasons;
}

/** Dart's `num.round()` rounds halves away from zero; JS rounds them up. */
function dartRound(value: number): number {
  return value < 0 ? -Math.round(-value) : Math.round(value);
}

function headline(side: SeatSide): string {
  switch (side) {
    case 'left':
      return 'Sit on the LEFT for the best ride';
    case 'right':
      return 'Sit on the RIGHT for the best ride';
    default:
      return 'Either side works for this trip';
  }
}

function neutral(input: EngineInput, why: string): SeatRecommendation {
  const scores: SideScores = {comfort: 50, scenic: 50, weather: 50, total: 50};
  return {
    recommendedSide: 'either',
    confidence: 0.1,
    leftScores: scores,
    rightScores: scores,
    headline: 'Either side works for this trip',
    reasons: [why],
    etaSeconds: input.durationSeconds,
    crowdLevel: estimateCrowd(input.departure, input.distanceMeters),
    sunOnRightFraction: 0.5,
    attractions: [],
    weatherSamples: input.weatherSamples,
  };
}
