<!-- Paste this block into README.md's "Version history" section, after the V2 block. -->

### 🔵 V2.1 — hardening release

*Goal: make V2 safe to ship and more honest about its accuracy.*

- **Security:** API keys moved off the device behind Cloud Functions, App Check (Play Integrity), anonymous and rate-limited community reports with rounded locations, hardened Firestore rules, account deletion, and backup protection for trusted contacts.
- **Reliability:** Cloud engine fixed and kept in lockstep with the on-device engine by a Dart/TypeScript parity test, Node.js 22 functions, resumable live journeys with a guaranteed GPS stop, and a daily purge of expired data.
- **Accuracy:** forecast-based weather for future trips, better scenic-side classification, pace-aware (not traffic-aware) ETAs, data freshness on emergency places, independent-report crowd levels, and a reliability card that says how sure each recommendation is.
- **Performance:** heavy route work off the UI thread, parallel and cached API calls, lighter map rendering, and a battery saver for live tracking.

Details: [docs/CHANGELOG_v2.1.md](docs/CHANGELOG_v2.1.md) · Security setup: [docs/SECURITY.md](docs/SECURITY.md) · Test protocols: [docs/PERFORMANCE_TESTING.md](docs/PERFORMANCE_TESTING.md), [docs/RESILIENCE_TESTING.md](docs/RESILIENCE_TESTING.md)

> **Setup note:** v2.1 release builds call a Cloud Functions backend, which needs the Firebase **Blaze** (pay-as-you-go) plan. See `docs/SECURITY.md`.
