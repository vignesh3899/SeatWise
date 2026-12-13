<!--
SeatWise — Flutter bus journey planner and smart seat recommendation app.
Keep this README accurate to the current main branch. Update the release
timeline and screenshots when shipping a new version.
-->

<p align="center">
  <img src="./docs/images/banner.png" alt="SeatWise — smart bus journey planner app banner" width="100%" />
</p>

<h1 align="center">SeatWise 🚌</h1>

<p align="center">
  <strong>Smarter seat choices. Better-informed journeys.</strong><br/>
  A route-aware bus journey planner that recommends the better side to sit on using sunlight, scenery and weather — with a toolkit for comfort, safety and travel awareness.
</p>

<p align="center">
  <a href="https://github.com/vignesh3899/SeatWise/releases"><img src="https://img.shields.io/github/v/release/vignesh3899/SeatWise?display_name=tag&logo=github&color=2ea44f" alt="Latest GitHub release" /></a>
  <a href="https://github.com/vignesh3899/SeatWise"><img src="https://img.shields.io/github/last-commit/vignesh3899/SeatWise/main?logo=git" alt="Last commit on main" /></a>
  <a href="https://github.com/vignesh3899/SeatWise"><img src="https://img.shields.io/github/stars/vignesh3899/SeatWise?style=flat&logo=github" alt="GitHub stars" /></a>
  <img src="https://img.shields.io/badge/Platform-Android%20%7C%20Flutter-02569B?logo=flutter&logoColor=white" alt="Flutter and Android" />
  <img src="https://img.shields.io/badge/Backend-Firebase-FFCA28?logo=firebase&logoColor=black" alt="Firebase backend" />
  <img src="https://img.shields.io/badge/State-Riverpod-40C4FF" alt="Riverpod state management" />
  <a href="./LICENSE"><img src="https://img.shields.io/badge/License-MIT-blue.svg" alt="MIT License" /></a>
</p>

<p align="center">
  <a href="#-overview">Overview</a> ·
  <a href="#-why-seatwise">Why SeatWise?</a> ·
  <a href="#-features">Features</a> ·
  <a href="#-project-timeline">Timeline</a> ·
  <a href="#-screenshots">Screenshots</a> ·
  <a href="#-how-it-works">How it works</a> ·
  <a href="#-technology-stack">Tech stack</a> ·
  <a href="#-ai-assisted-development--engineering-approach">AI development</a> ·
  <a href="#-getting-started">Setup</a> ·
  <a href="#-privacy-and-data-transparency">Privacy</a> ·
  <a href="#-testing">Testing</a> ·
  <a href="#-credits--acknowledgements">Credits</a>
</p>

---

## 📖 Overview

**SeatWise** is a Flutter-based smart bus journey planner designed to help passengers make a more informed seating choice before travelling. Enter an origin, destination and departure time; SeatWise analyses route conditions and recommends whether the **left or right side** is likely to offer the more suitable experience.

The recommendation combines:

- ☀️ **Sunlight and shade** — estimates which side of the vehicle receives more sun along the route.
- 🏞️ **Scenic points** — identifies mapped attractions and places of interest near the journey.
- 🌦️ **Weather along the route** — adds weather context at sampled route locations.
- 🧭 **Route context** — uses route geometry, direction and estimated travel time.
- 💺 **Seat preferences** — supports additional seat guidance for sleep, motion comfort and personal preferences.

SeatWise has grown beyond a seat recommendation tool. Its **Journey Toolkit** brings together route-aware travel utilities such as emergency-stop discovery, night and road information, community crowd reports, mobile-network coverage estimates and live journey progress.

> **Data transparency matters:** SeatWise distinguishes live device data, community-submitted reports, mapped information and calculated estimates. Missing data is not presented as a confirmed fact.

## 🌟 Why SeatWise?

Most travel applications focus on booking tickets, finding routes or tracking vehicles. SeatWise explores another part of public transportation: **helping passengers make more informed decisions about their seat and overall journey.**

Rather than focusing on navigation alone, SeatWise brings together route-aware seat recommendations and a collection of passenger-focused travel tools.

### What makes the project different?

- **Intelligent seat selection:** Recommends a more suitable side of the bus using estimated sunlight exposure, route direction, weather and scenic surroundings.
- **Journey comfort:** Provides additional guidance for sleeping, motion comfort and personalised seating preferences.
- **Passenger awareness:** Brings together emergency-facility discovery, night and road information, and community-based crowd reports.
- **Connectivity awareness:** Estimates mobile-network coverage along the route using available cell-tower data.
- **Journey tracking:** Helps passengers monitor journey progress and estimated arrival information.
- **Integrated experience:** Combines multiple travel-related utilities in one Flutter application rather than requiring passengers to switch between separate tools.

### How unique is the concept?

The individual ideas behind SeatWise are not all new. Sun-aware seat recommendations, route planning, crowd information and transport tracking have appeared in other applications and projects. SeatWise's differentiator is its **combination of passenger-oriented features in one route-aware application**, with seat selection and journey comfort at its centre.

This README does not claim that SeatWise is the first or only application with these capabilities. Its goal is to explain the particular product direction and feature combination explored by this project.

**The idea behind SeatWise is simple: a better journey is not just about reaching your destination. It is also about making informed decisions along the way.**

---

## 🎬 Project showcase

<p align="center">
  <a href="https://github.com/user-attachments/assets/790b9370-3923-44f1-a2dc-4d8833a7eb3d">
    <img src="./assets/seatwise-preview.png" width="850" alt="SeatWise Flutter bus journey planner app video preview" />
  </a>
</p>
<p align="center"><strong>▶ Select the preview to watch the SeatWise app showcase.</strong></p>

---

## ✨ Features

### 🪑 Smart seat recommendation

| Feature | Description |
|---|---|
| Left / right recommendation | Compares route conditions and suggests a side, or indicates when the difference is small. |
| Sun and shade analysis | Calculates sun position along route segments using departure time and travel heading. |
| Scenic highlights | Finds mapped attractions near the route and associates them with a side of travel. |
| Weather context | Retrieves weather information for sampled points along the journey. |
| Recommendation explanation | Presents the factors behind the suggested side in plain language. |
| Journey history | Keeps a record of previous journeys for later reference. |

### 🧰 Journey Toolkit

| Tool | What it does | Data classification |
|---|---|---|
| 🏥 Emergency Stop Finder | Finds mapped hospitals, police stations, pharmacies and other useful facilities near the route. | OpenStreetMap data |
| 🌙 Night & Road Alerts | Shows after-dark route context, mapped road information and available traveller reports. | Map data / community reports |
| 🚏 Bus-Stop Crowd Estimator | Summarises recent crowd reports for stops along the route. | Community reports / estimate |
| 😴 Best Seat for Sleeping | Scores seats using route and comfort factors such as sun exposure, curves and ride context. | Estimate |
| 🤢 Motion-Sickness-Friendly Seat | Uses route curvature and bend information to estimate relative motion comfort. | Estimate |
| 🙋 Personalised Seat Recommendation | Combines saved seat preferences with journey conditions. | Preferences / estimate |
| 📶 Mobile Network Coverage | Uses mapped cell-tower records to estimate coverage patterns along the route. | Map data / estimate |
| 📍 Live Journey | Tracks journey progress on the device, estimates arrival and supports manual progress sharing. | Live device data |

### 🔐 Account, community and reliability

- Firebase email/password authentication.
- Account deletion workflow.
- Community road and bus-stop reports with pseudonymous report content.
- Firestore security rules and indexed report queries.
- Backend validation and rate limiting for supported callable operations.
- Caching, request de-duplication and improved API error handling.
- Unit and integration tests for important application logic.

---

## 🗓️ Project timeline

SeatWise has evolved in focused milestones — from the original seat-side recommendation concept to a broader journey toolkit.

<details open>
<summary><strong>Milestone 1 — V1: Smart seat recommendation</strong></summary>

The first release established the core idea: use route conditions to help a passenger choose the more suitable side of a bus.

- Built the Flutter application and primary journey-planning flow.
- Added route retrieval and route sampling.
- Implemented sun-position and shade calculations.
- Added scenic-point discovery and weather context.
- Created the deterministic left/right recommendation engine.
- Added Firebase authentication, journey history and the initial app experience.
</details>

<details open>
<summary><strong>Milestone 2 — V2: Journey Toolkit</strong></summary>

The second major phase expanded SeatWise from a seat recommender into a set of route-aware travel tools.

- Introduced the Journey Toolkit and its eight travel utilities.
- Added emergency-stop discovery and night/road route context.
- Added community-based bus-stop crowd reporting.
- Added seat guidance for sleeping, motion comfort and personal preferences.
- Added mobile-network coverage estimation.
- Added live journey progress and arrival-related notifications.
- Improved route analysis, caching, data labels and test coverage.
</details>

<details open>
<summary><strong>Milestone 3 — V2.1: Security, community and engineering improvements</strong></summary>

V2.1 focused on strengthening the app and its supporting backend while refining the expanded feature set.

- Added account deletion support.
- Improved pseudonymous community reporting.
- Strengthened backend validation, security controls and rate limiting.
- Updated Firestore security rules and required composite indexes.
- Improved API handling, caching and reliability.
- Added and refined automated tests.
- Updated project documentation and release assets.
</details>

<p align="center">
  <strong>V1</strong> — Smart seat choice
  &nbsp; → &nbsp;
  <strong>V2</strong> — Journey Toolkit
  &nbsp; → &nbsp;
  <strong>V2.1</strong> — Security & reliability
</p>

> **Timeline note:** Milestones are presented by development phase rather than calendar date. Check [GitHub Releases](https://github.com/vignesh3899/SeatWise/releases) and the [commit history](https://github.com/vignesh3899/SeatWise/commits/main/) for exact release dates and changes.

---

## 📱 Screenshots

<p align="center">
  <img src="./docs/images/mockup_home.png" alt="SeatWise home screen and journey planner" width="44%" />
  <img src="./docs/images/planner.png" alt="SeatWise route planning screen" width="44%" />
  <br/>
  <img src="./docs/images/mockup_recommendation.png" alt="SeatWise left or right seat recommendation" width="44%" />
  <img src="./docs/images/mockup_recommendation2.png" alt="SeatWise journey recommendation details" width="44%" />
  <br/>
  <img src="./docs/images/mockup_recommendationv2.png" alt="SeatWise V2 recommendation interface" width="44%" />
  <img src="./docs/images/mockup_recommendationv21.png" alt="SeatWise V2.1 recommendation interface" width="44%" />
</p>

---

## 🧠 How it works

For a selected origin, destination and departure time, the recommendation flow broadly follows these steps:

1. **Build the route:** request route geometry and an estimated duration from OpenRouteService.
2. **Sample the journey:** split the route into manageable segments and calculate the approximate heading and travel time for each segment.
3. **Analyse sunlight:** calculate the sun's position for each segment and estimate exposure on the left and right sides.
4. **Add weather context:** use available weather data to refine the comfort context.
5. **Find scenic points:** query OpenStreetMap data for attractions near the route and associate them with the direction of travel.
6. **Score both sides:** combine the supported factors into a deterministic recommendation and explain the result.

The Journey Toolkit reuses route information for additional calculations, including route curvature, after-dark travel context, nearby facilities, seat scoring and journey progress.

### Architecture at a glance

```text
Flutter UI
   │
   ▼
Riverpod Providers / Controllers
   │
   ▼
Repositories ── typed results and error handling
   │
   ├──────────────► Services ── external APIs / Firebase
   │
   └──────────────► Domain Engines ── route and seat calculations

Firebase Cloud Functions
   └── supported server-side recommendation and backend operations
```

---

## 🧱 Technology stack

| Area | Technologies |
|---|---|
| Mobile application | Flutter, Dart |
| State management | Riverpod |
| Backend platform | Firebase |
| Authentication | Firebase Authentication |
| Database | Cloud Firestore |
| Server-side logic | Firebase Cloud Functions |
| Maps and route display | OpenStreetMap data, Flutter Map |
| Routing | OpenRouteService |
| Weather | OpenWeather |
| Geocoding and places | Nominatim and Overpass API |
| Network coverage data | OpenCelliD (optional API key) |
| Location and journey progress | Geolocator |
| Local notifications | Flutter Local Notifications |
| Testing | Flutter Test, integration tests |

---

## 🤖 AI-Assisted Development & Engineering Approach

### More than an AI-generated app

SeatWise was developed using a **human-directed, AI-assisted software development workflow**.

Rather than relying on a single prompt to generate an application, the project evolved through product planning, architectural decisions, feature development, visual iteration, debugging, testing and deployment.

The product vision, core concept, feature requirements, application flow and overall architecture were directed by the project creator. AI tools were used as development collaborators to help translate that direction into a working Flutter application.

### 🧠 Human-directed product development

The project began with a practical question:

**How can a bus passenger make better decisions about their seat and overall travel experience?**

That question evolved into the SeatWise concept.

The product direction included:

- Defining the application's purpose and target users.
- Planning the feature set and development roadmap.
- Designing the application flow and user experience.
- Establishing the overall technical architecture.
- Identifying external APIs and data sources.
- Prioritising features across successive releases.

AI assisted with implementation, but the product direction and architectural decisions were driven by the creator.

### 🛠️ Technology and AI collaboration

SeatWise uses Flutter and Dart for application development, supported by backend services, external APIs and development tools.

| Technology / Tool | Role |
|---|---|
| Flutter | Cross-platform mobile application framework |
| Dart | Primary application programming language |
| Riverpod | Application state management and dependency management |
| Firebase Authentication | User authentication |
| Cloud Firestore | Application data and community reports |
| Firebase Cloud Functions | Backend functionality |
| OpenRouteService | Route and direction data |
| OpenWeather | Weather information |
| OpenStreetMap services | Mapping and geographic information |
| OpenCelliD | Cell-tower data for network coverage estimates |
| Claude (Anthropic) | AI-assisted source-code development, visual design and UI implementation |
| ChatGPT (OpenAI) | AI-assisted debugging, troubleshooting, technical guidance and deployment assistance |

### 🔄 Development workflow

The development process involved three main areas of responsibility:

**1. Product direction — Human**

- Defined the original idea and product vision.
- Planned the features and user journey.
- Established the design direction and application architecture.
- Reviewed development decisions and feature requirements.

**2. Implementation — Claude**

- Assisted with Flutter and Dart source-code development.
- Helped implement application screens and visual elements.
- Assisted with UI design and design iterations.
- Helped translate feature requirements into application code.

**3. Debugging and deployment — ChatGPT**

- Assisted in investigating compilation and runtime errors.
- Helped troubleshoot API integrations and Firebase configuration.
- Supported testing and resolving implementation issues.
- Provided technical guidance through Git workflows and deployment preparation.

This workflow was iterative: implementation was followed by testing, debugging, refinement and further development.

### 🏗️ Engineering beyond code generation

An important aspect of SeatWise is that it is not simply a collection of generated screens.

The application brings together several engineering responsibilities:

- **Application architecture:** Organising features, providers, repositories, services and business logic.
- **State management:** Managing application state and dependencies using Riverpod.
- **API integration:** Connecting external services with different data formats and availability.
- **Backend integration:** Working with Firebase Authentication, Firestore and Cloud Functions.
- **Domain logic:** Implementing route-aware calculations and passenger-focused recommendation engines.
- **Data handling:** Processing route information, weather data and community-submitted reports.
- **Testing and debugging:** Iteratively identifying and resolving issues during development.
- **Release preparation:** Building and preparing the Android application for distribution.

The project follows a modular approach to keep different responsibilities separated and make future development easier.

For reference, see the official [Flutter App Architecture Guide](https://docs.flutter.dev/app-architecture/guide).

### 💡 What makes this development approach interesting?

AI-assisted application development is becoming increasingly accessible. However, generating code is only one part of building a software product.

SeatWise demonstrates a workflow in which AI tools assist with implementation while the human creator remains responsible for product vision, requirements, architecture, decisions and direction.

The project explores how multiple AI tools can contribute to different stages of an application development lifecycle:

**Human vision → Architecture → AI-assisted implementation → Integration → Testing → Debugging → Deployment**

The objective was not simply to generate an application quickly. It was to develop, refine and prepare a multi-feature Flutter application through continuous collaboration between human direction and AI-assisted engineering.

### 📌 An important distinction

SeatWise is an **AI-assisted developed application, not an AI-powered application**.

AI tools were used during the software development process. The application's travel recommendations and features are implemented through programmed logic, external data services and backend integrations rather than relying on an AI model to generate every recommendation at runtime.

---

## 🚀 Getting Started

### 📱 For Users — Download SeatWise

You don't need Flutter or Android Studio to install SeatWise.

1. Visit the [**SeatWise – Latest Releases**](https://github.com/vignesh3899/SeatWise/releases) page.
2. Download the latest `app-release.apk` file.
3. Open the downloaded APK on your Android device.
4. If prompted, allow installation from this source in your device settings.
5. Install and launch SeatWise.

### 💻 For Developers — Run from Source

These instructions are for developers setting up the project locally.

### Prerequisites

- Flutter SDK and Dart SDK compatible with the constraints in [pubspec.yaml](./pubspec.yaml).
- Android Studio or another Android SDK installation.
- A physical Android device or Android emulator.
- Node.js and npm for Firebase Functions.
- Firebase CLI and FlutterFire CLI.

### 1. Clone the repository

```bash
git clone https://github.com/vignesh3899/SeatWise.git
cd SeatWise
```

### 2. Install Flutter dependencies

```bash
flutter pub get
```

### 3. Configure Firebase

Configure the app with your own Firebase project:

```bash
dart pub global activate flutterfire_cli
flutterfire configure
```

Enable **Email/Password** authentication in the Firebase Console. Configure Firestore and Cloud Functions according to the deployment guides in the repository.

### 4. Configure environment variables

Create your local environment file from the example:

```powershell
# Windows PowerShell
Copy-Item .env.example .env
```

```bash
# macOS / Linux
cp .env.example .env
```

Add the API credentials required by the services you want to use. OpenCelliD is optional and is used for network-coverage estimates.

> **Security warning:** Flutter assets are bundled into the application and can be extracted from an APK. Do not treat API keys stored in a client-side `.env` file as secrets. Use provider restrictions, quotas and server-side proxies where appropriate. Never commit real credentials, service-account files or private signing keys.

### 5. Run the app

```bash
flutter run
```

### 6. Build an Android APK

For a local release build:

```bash
flutter build apk --release
```

The APK is generated at:

```text
build/app/outputs/flutter-apk/app-release.apk
```

For public distribution, configure Android release signing with your own protected upload/release key. Do not publish a debug-signed APK as a production release.

### Firebase deployment

Review the Firebase project configuration and security rules before deploying. When the project is correctly configured, the repository's Firestore rules and indexes can be deployed with:

```bash
firebase deploy --only firestore:rules,firestore:indexes
```

Deploy Cloud Functions separately after reviewing their environment configuration, secrets and billing requirements. Do not deploy to a production Firebase project without checking the active project and billing plan.

---

## 🗂️ Repository structure

```text
SeatWise/
├── android/              # Android application configuration
├── assets/               # App icon and splash assets
├── config/               # Example configuration files
├── docs/                 # Setup guides, release notes and README images
├── functions/            # Firebase Cloud Functions
├── integration_test/     # App-level integration tests
├── lib/
│   ├── config/            # Environment and theme configuration
│   ├── core/              # Shared utilities, constants and result types
│   ├── engine/            # Route, sun, seat and journey calculations
│   ├── models/            # Domain models
│   ├── providers/         # Riverpod providers and controllers
│   ├── repositories/      # Data access and domain repositories
│   ├── screens/           # Application screens
│   ├── services/          # API, Firebase and device services
│   └── widgets/           # Reusable UI components
├── test/                  # Unit and widget tests
├── .env.example           # Environment variable template
├── firebase.json          # Firebase CLI configuration
├── firestore.rules        # Firestore security rules
├── firestore.indexes.json
└── pubspec.yaml           # Flutter dependencies and assets
```

---

## 🧪 Testing

Run the Flutter test suite:

```bash
flutter test
```

Run the primary integration test:

```bash
flutter test integration_test/app_test.dart
```

Build the Cloud Functions TypeScript project:

```bash
cd functions
npm install
npm run build
```

Some integration and API-dependent behaviour requires a configured Firebase project, valid API credentials, network access and a device/emulator. Pure calculation tests should be kept independent of external services wherever possible.

---

## 🔒 Privacy and data transparency

SeatWise aims to make the source and limitations of journey information visible.

- **Live journey location:** GPS progress is processed on the device for journey tracking. Review the current implementation and permissions before relying on this behaviour.
- **Manual sharing:** Progress sharing is user-initiated; it is not intended to be covert or continuous tracking.
- **Community reports:** Reports are traveller-submitted and should be treated as unverified information, not official incident confirmation.
- **Map information:** OpenStreetMap and cell-tower datasets can be incomplete or out of date.
- **Estimates:** Seat comfort, crowd context and network coverage are calculated or inferred from available inputs; they are not guaranteed measurements.
- **Credentials:** Users and self-hosters must protect API keys, Firebase configuration and release-signing material.

### Data labels

| Label | Meaning |
|---|---|
| **Live** | Information obtained from the device or a live service at the time of use. |
| **Community report** | Information submitted by another SeatWise traveller; not independently verified. |
| **Map data** | Information from OpenStreetMap or another mapped dataset; may be incomplete or outdated. |
| **Estimate** | A value calculated by SeatWise from available route or contextual information. |

---

## ⚠️ Known limitations

- Seat recommendations use a generic bus-seat layout and estimated comfort factors. They do not know every operator's actual seating plan, suspension, road surface or vehicle condition.
- Crowd information depends on recent community reports. No recent report does not mean a stop is empty.
- Road information depends on mapped data and traveller submissions. An empty alert list does not prove that a road is clear.
- Mobile coverage is estimated from available cell-tower records; it is not a live signal-strength measurement.
- Emergency facility details, phone numbers and opening hours may be missing or outdated. Verify critical information independently.
- Journey ETA is an estimate and may not account for current traffic, delays or service disruptions.
- Seat comfort guidance is informational and is not medical advice.

---

## 🌍 External services and attribution

| Service | Purpose |
|---|---|
| [OpenRouteService](https://openrouteservice.org/) | Route directions and route geometry |
| [OpenWeather](https://openweathermap.org/) | Weather context |
| [OpenStreetMap](https://www.openstreetmap.org/) | Map data |
| [Nominatim](https://nominatim.org/) | Geocoding |
| [Overpass API](https://overpass-api.de/) | Nearby places, facilities and road-related map features |
| [OpenCelliD](https://opencellid.org/) | Crowdsourced cell-tower records |
| [Firebase](https://firebase.google.com/) | Authentication, database and backend functions |

Please follow each provider's terms of use, attribution requirements, rate limits and API policies when running your own instance.

---

## 🤝 Contributing

Contributions, bug reports and practical suggestions are welcome.

1. Fork the repository.
2. Create a focused branch: `git checkout -b feature/your-feature`.
3. Keep the existing separation between UI, providers, repositories, services and domain logic.
4. Add or update tests for behaviour you change.
5. Run relevant tests and checks.
6. Open a pull request with a clear summary, testing notes and screenshots for UI changes.

For bugs, include the app version, device/Android version, steps to reproduce and relevant logs. Remove API keys, personal data and authentication tokens before sharing logs.

---

## 📦 Releases and downloads

- **Source code:** [Browse the repository](https://github.com/vignesh3899/SeatWise)
- **Android APKs and release notes:** [GitHub Releases](https://github.com/vignesh3899/SeatWise/releases)
- **Change history:** [Commits on main](https://github.com/vignesh3899/SeatWise/commits/main/)

Download APKs only from releases published by this repository owner. Check the release notes and version before installing.

---

## 📄 License

SeatWise is distributed under the [MIT License](./LICENSE). See the license file for permissions and conditions.

## 🙌 Credits & Acknowledgements

SeatWise was developed through a combination of personal vision, AI-assisted development and collaborative problem-solving.

| Contribution | Credit |
|---|---|
| Idea, concept, design direction, user flow and architecture | **Vignesh (Project Creator)** |
| Source-code development, visual design and UI implementation | **Claude (Anthropic)** |
| Debugging, troubleshooting, technical guidance and deployment assistance | **ChatGPT (OpenAI)** |

The concept, product vision, feature planning, application flow and overall architecture were driven by the project creator. AI tools assisted throughout the development process, helping turn that vision into a working application.

**Built with human vision, developed through AI collaboration, and refined through continuous engineering.**

<p align="center">
  <strong>Made with Flutter and a focus on more informed journeys. 💚</strong><br/>
  <a href="https://github.com/vignesh3899/SeatWise">Explore SeatWise on GitHub</a>
</p>
