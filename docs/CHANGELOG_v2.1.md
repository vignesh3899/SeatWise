# SeatWise v2.1 changelog

v2.1 is a security, reliability and accuracy release on top of V2.

## Security
- Provider API keys are no longer shipped in the APK. Release builds use Cloud Functions proxies (`orsRoute`, `weatherProxy`, `towerCount`); local debugging uses `--dart-define-from-file`.
- Community reports are written only by Cloud Functions: validated, rate limited, stored without any user id and with positions rounded to about 220 m.
- Firestore rules rewritten: deny by default, strict field checks, journeys cannot be edited (ownership is immutable), reports are read-only for clients.
- Firebase App Check (Play Integrity) is activated in the app and enforced by every Cloud Function.
- Account deletion: Profile > Delete account and data removes journeys, feedback, profile, reports and the sign-in account.
- Trusted contacts, seat preferences and the in-progress journey are excluded from Android cloud backups.

## Reliability
- Fixed the Cloud Functions OpenRouteService URL (the path was duplicated, so the cloud engine could never work).
- Cloud Functions upgraded to Node.js 22 (Node 20 reached end of life).
- The TypeScript engine now matches the Dart engine exactly (confidence calculation and explanation text had drifted). A parity test suite guards this.
- Live journeys survive interruptions: automatic GPS restarts, a resume banner after the app is closed or killed, a watchdog and stop-on-sign-out so GPS always stops, and a battery saver mode.
- Expired community data is purged daily whether or not a Firestore TTL policy is enabled.
- Double taps on "Find my seat" no longer start duplicate API calls.

## Accuracy and product quality
- Weather for a future trip now uses the 3-hourly forecast for the time the bus reaches each point (live weather only for departures within about 90 minutes; nothing beyond the 5-day horizon).
- Attraction "ratings" are now called prominence scores (saved journeys still load).
- Scenic side classification measures distance to the route segment instead of the infinite line, which fixed attractions far ahead being assigned a side.
- ETA uses your pace so far (including stops) once enough is known, and is always labelled as not traffic-aware.
- Emergency places show when OpenStreetMap data was last verified or edited, warn when it is over 2 years old, and link to OpenStreetMap to fix it.
- Reports flagged by 3 different people are hidden; crowd levels need 2 independent reports.
- Coverage separates "no tower records" (unknown) from "few towers" (possibly weak) and from a failed lookup.
- Custom bus layouts and a 5-seat back-row preset.
- A reliability card explains how sure each recommendation is and where every input came from; the offline state has a banner.

## Performance
- Heavy route work (analysis, simplification, the engine, large JSON) runs on a background isolate; weather and attractions load in parallel; routes, forecasts and report reads are cached; the map draws a simplified line with less tile buffering.
