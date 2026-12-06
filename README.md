<p align="center">
  <img src="./docs/images/banner.png" alt="SeatWise banner" width="100%" />
</p>

<h1 align="center">SeatWise 🚌☀️</h1>

<p align="center">
  <b>Which side should you sit on? SeatWise tells you — and why.</b><br/>
  Sun & shade prediction, scenic views, weather, and crowd level, blended into one confident LEFT / RIGHT pick. 🪑✨
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-3.27%2B-02569B?logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/Firebase-Auth%20%7C%20Firestore%20%7C%20Functions-FFCA28?logo=firebase&logoColor=black" alt="Firebase" />
  <img src="https://img.shields.io/badge/Dart-3.6%2B-0175C2?logo=dart&logoColor=white" alt="Dart" />
  <img src="https://img.shields.io/badge/State%20management-Riverpod-40C4FF" alt="Riverpod" />
  <img src="https://img.shields.io/badge/version-V1%20%E2%86%92%20V2-8A2BE2" alt="Versions V1 and V2" />
  <img src="https://img.shields.io/badge/license-MIT-lightgrey" alt="License" />
  <img src="https://img.shields.io/badge/PRs-welcome-brightgreen" alt="PRs welcome" />
</p>

<p align="center">
  <a href="#-features">Features</a> •
  <a href="#-version-history">Version history</a> •
  <a href="#-journey-toolkit-version-2">Journey toolkit</a> •
  <a href="#-screenshots">Screenshots</a> •
  <a href="#-how-it-works">How it works</a> •
  <a href="#-getting-started">Getting started</a> •
  <a href="#-project-structure">Project structure</a> •
  <a href="#-privacy--data-transparency">Privacy</a> •
  <a href="#-testing">Testing</a> •
  <a href="#-credits">Credits</a>
</p>

---

## 📖 About

**SeatWise** recommends whether you should sit on the **LEFT** or **RIGHT** side of a vehicle (buses first) for your specific trip — based on:

- ☀️ **Sun & shade prediction** along your route and departure time
- 🏞️ **Scenic views** and nearby highly-rated attractions
- 🌦️ **Weather** at each point along the journey
- 👥 An estimated **crowd level** and **ETA**
- 💬 A clear, plain-English **explanation of why**

And once you know where to sit, the **Journey toolkit** helps with the rest of the trip: emergency stops, night and road alerts, bus-stop crowds, the best seat for sleeping or avoiding motion sickness, mobile coverage, and a privacy-first **live journey** view. 🧰

It's a production-oriented **Flutter + Firebase** app with clean architecture, Riverpod state management, and a deterministic recommendation engine that runs both **on-device** (offline-aware) and **in the cloud** (Firebase Cloud Functions). Everything runs on **free APIs only** — OpenRouteService, OpenWeather, OpenStreetMap (Nominatim + Overpass), OpenCelliD (optional) and a local SunCalc port.

---
## 🎬 SeatWise — Project Showcase

<p align="center">
  <a href="https://github.com/user-attachments/assets/790b9370-3923-44f1-a2dc-4d8833a7eb3d">
    <img src="./assets/seatwise-preview.png" width="850" alt="SeatWise Demo">
  </a>
</p>

<p align="center">
  <b>▶ Click the preview to watch SeatWise in action</b>
</p>

## ✨ Features

> `V1` = the original SeatWise release · `V2` = the Journey toolkit and optimisation release. Full story in the [version history](#-version-history).

| | |
|---|---|
| 🧭 **Smart seat recommendation** `V1` | Deterministic scoring engine blends comfort (shade), scenery, and weather into one LEFT / RIGHT / either call |
| 🗺️ **Route-aware** `V1` | Real driving routes via OpenRouteService, sampled into segments with sun position computed for each |
| 🌤️ **Live weather timeline** `V1` | See conditions change along your route, not just at the start |
| 🏞️ **Scenic highlights** `V1` | Nearby attractions pulled from OpenStreetMap, grouped by side of travel |
| 🕒 **Journey history** `V1` | Every trip is saved automatically — revisit past recommendations any time |
| 🧰 **Journey toolkit** `V2` | Safety, seat-comfort, coverage and live-trip tools for the selected route — see [below](#-journey-toolkit-version-2) |
| 🏷️ **Honest data labels** `V2` | Every result is tagged *Live*, *Community report*, *Map data (not real-time)* or *Estimate* — nothing is invented when data is missing |
| 🔐 **Firebase Auth** `V1` | Email/password sign-up, sign-in, and password reset |
| 🌗 **Light & dark mode** `V1` | Full Material 3 theming from a single seed colour |
| 🧊 **Liquid-glass, 3D-interactive UI** `V1` | Frosted glass cards (`GlassContainer`) and drag-to-tilt 3D cards with a moving light sheen (`TiltCard`) |
| 🎬 **Animated splash screen** `V1` | A branded, animated launch experience, with native splash config included |
| 🎨 **Custom app icon** `V1` | Seat + sun mark, generated for both Android (adaptive icon) and iOS |
| 😄 **Emoji-forward UI** `V1` | Friendly, expressive copy throughout — this app doesn't take itself too seriously |

---

## 📜 Version history

SeatWise was built in two stages: **V1** got the core idea right (which side to sit on, and why), and **V2** grew the app from a seat picker into a full journey companion.

### 🟢 V1 — the seat recommender

*Goal: give one confident LEFT / RIGHT answer for a trip, with a plain-English reason.*

- **Core idea:** sun and shade prediction along a real driving route, blended with scenery and weather into a single recommendation.
- **Engine:** a dependency-free SunCalc port, route sampling into ~2 km segments, and a deterministic scoring engine — written twice (Dart on-device, TypeScript in Cloud Functions) so the app can use either.
- **App:** Flutter + Firebase (Auth, Firestore, Functions), Riverpod state management, a layered architecture (UI → providers → repositories → services/engine) and typed `Result` / `Failure` error handling.
- **Free APIs only:** OpenRouteService, OpenWeather, OpenStreetMap (Nominatim + Overpass).
- **Experience:** journey history, light/dark Material 3 theming, liquid-glass and 3D-tilt UI, animated splash, custom app icon.
- **Polish:** bug-fix passes on login and the seat recommendation, a new logo, cleanup of unused files, and the README, banner, previews and video showcase.

### 🟣 V2 — the journey toolkit

*Goal: help with everything about the trip after you know where to sit — safely and honestly.*

- **8 new tools** under one **Journey toolkit** button: emergency stop finder, night & road alerts, bus-stop crowd estimator, best seat for sleeping, motion-sickness seat, personalised seat, network coverage, and a privacy-first live journey. See the [toolkit](#-journey-toolkit-version-2).
- **Honest by design:** every result is labelled *Live*, *Community report*, *Map data* or *Estimate*, and missing data is shown as missing instead of being guessed.
- **Community layer:** traveller reports for road issues and stop crowds, backed by new Firestore rules and indexes.
- **Optimisation pass over V1 code:** shared sun-exposure calculation instead of duplicate logic, response caching and request de-duplication, retries with a fallback mirror, a capped history query, unused dependencies and bundled assets removed, and a fix so the routing API key is no longer printed to the console.
- **Release fix:** the `INTERNET` permission is now declared, so release builds can reach the network.
- **Tests:** pure-Dart unit tests for the new route maths, seat scoring, estimators, journey tracker and parsers, alongside the V1 engine tests.

| | V1 | V2 |
|---|---|---|
| **Question answered** | "Which side should I sit on?" | "How do I have the best, safest trip?" |
| **Seat advice** | LEFT / RIGHT / either | Left/right **plus** a specific seat, with sleep, motion and personal scores |
| **Route data** | Sun, weather, scenery | Adds curves, night, emergency stops, roadworks, stops, coverage |
| **Data from users** | Journey history, feedback | Adds road-issue and bus-stop crowd reports |
| **During the trip** | — | Live GPS progress, ETA, arrival alerts, manual SMS update |
| **Permissions** | Internet (declared for debug builds only) | Internet for release too, plus location, foreground service, notifications |
| **Trust model** | Explains its recommendation | Labels every data point by source and freshness |

> **Status:** V2 is the current development version. See *Known limitations* near the end of this README for what it does and doesn't cover.

---

## 📱 Screenshots

These are live screenshots captured directly from the running app, reflecting the actual widget tree and theme (lib/config/theme.dart, GlassContainer, TiltCard).

<p align="center">
  <img src="./docs/images/mockup_home.png" alt="Home screen preview" width="45%" />
  <img src="./docs/images/planner.png" alt="Home screen preview" width="45%" />
  &nbsp;&nbsp;
  <img src="./docs/images/mockup_recommendation.png" alt="Recommendation screen preview" width="45%" />
  <img src="./docs/images/mockup_recommendation2.png" alt="Recommendation screen preview" width="45%" />
  &nbsp;&nbsp;
  <img src="./docs/images/mockup_recommendationv2.png" alt="Recommendation screen preview" width="45%" />
  <img src="./docs/images/mockup_recommendationv21.png" alt="Recommendation screen preview" width="45%" />
</p>

---

## 🧰 Journey toolkit (Version 2)

Open any recommendation and tap **Journey toolkit**. Seat preferences and trusted contacts also live on the **Profile** tab.

| Feature | What you get | Data source |
|---|---|---|
| 🏥 **Emergency stop finder** | Hospitals, police stations and 24/7 pharmacies, clinics, fuel and food within 3 km of the route — distance from the start, directions, phone and opening hours when mapped | OpenStreetMap (Overpass) · *map data* |
| 🌙 **Night & road alerts** | How much of the trip is after dark, plus roadworks, closures and hazards, plus reports from other travellers — each with severity, location, time and source | OSM · *map data*, SeatWise users · *community reports* |
| 🚏 **Bus-stop crowd estimator** | Stops along the route with Low / Medium / High crowd and "last updated" — only from recent traveller reports (otherwise "No recent reports") | SeatWise users · *community reports* |
| 😴 **Best seat for sleeping** | Seat map coloured by score, a sleep-comfort score out of 100 and the reasons (ride smoothness, window, sun, noise, curves, trip length) | Route geometry + sun position · *estimate* |
| 🤢 **Motion-sickness seat** | Curve density and sharp-bend count from the actual route, with a motion-comfort score and explanation | Route geometry · *estimate* |
| 🙋 **Seat for me** | Your saved preferences (window, less sunlight, scenic views, sleeping comfort, less motion sickness) combined with route conditions | Your preferences + route · *estimate* |
| 📶 **Network coverage** | Coloured coverage bar along the route and the stretches that may have weak signal | OpenCelliD tower records · *map data* (optional key) |
| 📍 **Live journey** | GPS progress along the route, ETA, "arriving soon" / arrival / off-route notifications, and a one-tap progress SMS to trusted contacts | Device GPS · *live* |

> **Heads-up:** there is no free, global, real-time source for road incidents, bus locations or bus occupancy, so SeatWise doesn't pretend to have one. Where data is missing, the app says so instead of guessing.

---

## 🧠 How it works

For a given origin, destination and departure time, the engine:

1. Fetches a driving route from **OpenRouteService** (full polyline + ETA).
2. Samples the polyline into ~2 km **segments**, each with a travel heading and an estimated clock time.
3. Computes the **sun position** for each segment (a dependency-free SunCalc port) and decides which side of the vehicle the sun falls on — weighted by angle, intensity, and sky **clearness** from **OpenWeather**.
4. Finds scenic **attractions** near the route with **OpenStreetMap Overpass** and assigns each to the left or right of travel.
5. Blends three 0–100 sub-scores per side — **comfort** (shade), **scenery**, and **weather** — into a final score, picks the better side (or "either" when close), and writes a plain-English explanation.

**Version 2 builds on the same pieces:**

- A shared `SunExposureCalculator` feeds both the LEFT/RIGHT engine and the new `SeatAdvisor`, which scores every seat of a generic 2+2 or 2+1 bus layout for sleep, motion comfort and personal preferences, and explains each score.
- `RouteAnalyzer` measures how winding a route is, how the sun splits between the two sides, and how much of the trip is after dark.
- A `RouteCorridor` simplifies the route so a single Overpass `around` query can find facilities, stops and hazards along the whole path, with results cached and de-duplicated.
- Community reports (road issues and stop crowds) are bucketed on a coarse 0.1° grid so Firestore can read a whole route with a handful of indexed `whereIn` queries.
- `JourneyTracker` turns GPS fixes into progress, ETA, off-route and arrival state — pure Dart and unit-tested.

The exact same algorithm is implemented twice — in Dart (`lib/engine/`) and TypeScript (`functions/src/engines/`) — so the app can call the Cloud Function or fall back to the on-device engine transparently.

```
UI (screens/widgets)
      │  watches
Providers / Controllers (Riverpod)
      │  call
Repositories  ── translate errors into typed Failures, return Result<T>
      │  use
Services (HTTP clients)      Engine (pure, deterministic)
      │                          │
Free APIs (ORS/OpenWeather/OSM)  SunCalc + scoring
```

---

## 🚀 Getting started

### Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) 3.27+ (`flutter doctor` should be green)
- Android Studio (SDK + an emulator, or a physical device) / Xcode for iOS
- [Firebase CLI](https://firebase.google.com/docs/cli): `npm install -g firebase-tools`
- [FlutterFire CLI](https://firebase.google.com/docs/flutter/setup): `dart pub global activate flutterfire_cli`

### 1. Clone & configure Firebase

```bash
git clone https://github.com/vignesh3899/SeatWise.git
cd SeatWise
flutterfire configure
```

### 2. Firestore & Auth

```bash
firebase deploy --only firestore:rules,firestore:indexes
```

This deploys the rules and the composite indexes used by the community-report collections (`route_reports`, `stop_crowd_reports`). Index building can take a few minutes. Optionally add Firestore **TTL** policies on the `expireAt` field of both collections to auto-delete old reports.

Then enable **Email/Password** sign-in under **Build → Authentication** in the Firebase console.

### 3. Environment variables

```bash
cp .env.example .env
# then fill in OPEN_ROUTE_API_KEY, OPEN_WEATHER_API_KEY, etc.
# optional: OPENCELLID_API_KEY (free, https://opencellid.org) enables "Network coverage"
```

> `.env` is bundled into the app as an asset, so keys inside it can be extracted from a built APK. Keep them on free plans and restrict them in each provider's dashboard.

### 4. Install & run

```bash
flutter pub get
flutter run
```

**Android permissions** (already declared in `AndroidManifest.xml`): internet, fine/coarse location, foreground service (location) and notifications. Location and notification permissions are requested at runtime only when you start a **Live journey** or submit a report. The Gradle setup enables core-library desugaring, which `flutter_local_notifications` requires.

### 5. Generate the app icon & native splash screen

```bash
dart run flutter_launcher_icons
dart run flutter_native_splash:create
```

> Full step-by-step setup (with more detail on Cloud Functions, emulators, and troubleshooting) lives in `docs/`.

---

## 🗂️ Project structure

```
seatwise/
├── lib/
│   ├── config/        env, theme
│   ├── core/          Result, Failure, exceptions, constants, geo + route math, TTL cache
│   ├── models/         immutable domain models (+ JSON)
│   ├── services/       OpenRouteService, OpenWeather, Nominatim, Overpass, OpenCelliD, GPS, notifications, launcher, …
│   ├── repositories/   auth, journeys, feedback, places, recommendation, emergency, safety, crowd, coverage, seat preferences, trusted contacts
│   ├── engine/          SunCalculator, SunExposure, RouteSampler, RouteAnalyzer, SeatEngine, SeatAdvisor, CrowdEstimator, CoverageEstimator, JourneyTracker
│   ├── providers/       Riverpod providers & controllers (incl. live journey, route insights)
│   ├── screens/          auth, home, planner, recommendation, weather, scenic, map, history, feedback, profile, splash, toolkit
│   ├── widgets/          reusable UI — seat card, score bars, GlassContainer, TiltCard, RouteMap, SeatLayoutDiagram, DataKindChip, AsyncBody, …
│   ├── app.dart         MaterialApp + splash + auth gate
│   └── main.dart        bootstrap (Firebase, Crashlytics, dotenv)
├── functions/          Cloud Functions (TypeScript) — server-side engine
├── assets/
│   ├── icon/            app icon source (adaptive icon + foreground)
│   └── splash/          splash logo
├── test/                unit tests — engines, route math, parsers, caching, journey tracker, …
├── integration_test/    primary journey flow
└── docs/                setup & deployment guides, README images
```

---

## 🧪 Testing

```bash
flutter test                                   # unit + widget tests
flutter test integration_test/app_test.dart    # primary journey flow
cd functions && npm run build                  # type-checks the cloud engine
```

The business logic added in Version 2 (route geometry, seat scoring, crowd and coverage estimates, journey tracking, response parsers, caching) is covered by pure-Dart unit tests that need no device or network.

Manual checks worth doing on a device: start a **Live journey** and move the emulator location along the route (Extended controls → Location), submit a road report while standing on the route, and open each toolkit screen with airplane mode on to see the error and retry states.

---

## 🌐 Free API notes & limits

| API | Used for | Notes |
|---|---|---|
| [OpenRouteService](https://openrouteservice.org/) | Directions | Free key, generous daily quota |
| [OpenWeather](https://openweathermap.org/) | Weather along route | Free "current weather" tier |
| [Nominatim](https://nominatim.org/) (OSM) | Geocoding | Max ~1 req/sec, descriptive User-Agent required |
| [Overpass](https://overpass-api.de/) (OSM) | Attractions, emergency stops, bus stops, roadworks | Shared public instance — be gentle. Responses are cached for 30 min, with one retry and a public mirror as fallback |
| [OpenCelliD](https://opencellid.org/) | Network coverage estimate | Optional free key. Crowd-sourced tower records — an estimate, not signal strength. ≤ 8 requests per route, cached 24 h |
| SunCalc | Sun position | Local, dependency-free, no key needed |

---

## 🔒 Privacy & data transparency

- **Live location stays on your phone.** GPS positions are held in memory only; nothing is uploaded or stored.
- **Sharing is manual.** "Send progress" opens your SMS app with a one-time snapshot and a map link — you press send. It is not live tracking.
- **Trusted contacts are device-only** (up to 5, stored locally per account) and never uploaded.
- **Community reports hold no user id.** A report's document id starts with the author's uid so Firestore rules can verify the author, but the uid is not stored inside the readable document. The app only lets you submit a report when your GPS shows you are near the road or stop (a courtesy check on the phone, not a server-side guarantee).
- **Everything is labelled.** *Live* (measured on your device), *Community report* (unverified, other users), *Map data* (OpenStreetMap / OpenCelliD — may be outdated or incomplete) or *Estimate* (calculated by SeatWise).

## ⚠️ Known limitations

- Seat advice uses a **generic 2+2 or 2+1 seat template** and rule-of-thumb scoring. It does not know an operator's real seat map, suspension or road surface, and is not medical advice.
- **Crowd levels** exist only where travellers have reported them in the last 90 minutes. The "Typical crowd" figure on the main card is a time-of-day estimate, not live data.
- **Road alerts** come from OpenStreetMap and traveller reports. An empty list does not mean the road is clear.
- **Coverage** is a tower-density estimate. Rural areas are often poorly mapped, so "possibly weak" can mean "not mapped".
- **Emergency stops:** phone numbers and opening hours are shown only when mapped in OpenStreetMap and can be outdated. In an emergency call **112** (India's national emergency number).
- ETA is remaining distance over a blended speed; it does not know about traffic.

---

## 🖼️ Updating the screenshots with real captures

Once you have the app running on a device/emulator:

1. Take screenshots of the Home and Recommendation screens (⌘+S / device screenshot shortcut).
2. Drop them into `docs/images/`, e.g. `docs/images/screenshot_home.png`.
3. Swap the `<img>` `src` paths in the **Screenshots** section of this README to point at your new files.
4. Commit and push — GitHub renders README images straight from the repo, no external hosting needed.

---

## 🤝 Contributing

Issues and pull requests are welcome! If you're adding a feature, please:

1. Fork the repo and create a branch: `git checkout -b feature/my-feature`
2. Keep the architecture boundaries intact (UI → providers → repositories → services/engine)
3. Add/update tests where it makes sense
4. Open a PR with a clear description of the change

---

## 📄 License

Distributed under the MIT License. See `LICENSE` for details.

---

## 🙌 Credits

- Built by [**vignesh3899**](https://github.com/vignesh3899)
- App icon, splash screen, liquid-glass/3D UI components, banner, and this README were designed and implemented with **[Claude](https://claude.com)** (Anthropic) 🤖
- Map data © [OpenStreetMap](https://www.openstreetmap.org/copyright) contributors • Routing by [OpenRouteService](https://openrouteservice.org/) • Weather by [OpenWeather](https://openweathermap.org/) • Cell-tower data by [OpenCelliD](https://opencellid.org/)

<p align="center">Made with 💚 in Flutter + Firebase</p>
