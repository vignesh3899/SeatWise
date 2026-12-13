# SeatWise v2.1 performance testing protocol

The code changes for performance are in v2.1 (see the table). **The measurements themselves need real phones and could not be done by the developer tooling that produced v2.1.** Use this protocol, fill in the tables, and keep the results in your repo.

## What v2.1 already changed

| Area | Change |
|---|---|
| UI thread | Route simplification, route analysis, the recommendation engine and large JSON decoding run on a background isolate (`lib/utils/background.dart`). Each job shows up as a named task in DevTools (`route.analyze`, `route.corridor`, `engine.recommend`, `json.decode`). |
| Network | Weather and attractions are fetched in parallel. Routes cached 15 min, forecasts 30 min, current weather 10 min, Overpass 30 min, towers 24 h, report reads 60 s. Duplicate in-flight requests are merged. A second tap on "Find my seat" while loading is ignored. |
| Map | Drawn route simplified to at most 600 points, less tile buffering, repaint boundary. |
| Firestore | History limited to 50 journeys; report reads cached; report queries run only while a screen is open. |
| GPS | Normal mode about every 8 s / 30 m (was 5 s / 20 m). Battery saver: coarser accuracy about every 15 s / 100 m. Tracking always stops (arrival, Stop, sign-out, watchdog). |
| Assets | `assets/icon` no longer bundled; the only runtime image is a 10 KB logo. |

## Test devices

Test at least one of each, and write down the exact model and Android version:

| Class | Example | Used for |
|---|---|---|
| Low-end | 2-3 GB RAM, entry-level chipset | worst-case startup, jank, memory |
| Mid-range | 4-6 GB RAM | typical user |
| High-end | 8 GB+ RAM | upper bound |

Always test a **profile** build on a **real device** (not an emulator, not debug mode):
`flutter run --profile`

## 1. Cold-start and normal startup

```
flutter run --profile --trace-startup --verbose
```
This writes `build/start_up_info.json`. Record `timeToFirstFrameMicros` (divide by 1000 for ms). Do 5 cold starts (force-stop the app between runs) and 5 warm starts, and use the median.

| Device | Cold start median (ms) | Warm start median (ms) | Notes |
|---|---|---|---|
| | | | |

Suggested targets (adjust to your own goals): cold start under 2500 ms on mid-range.

## 2. CPU and memory with Flutter DevTools

1. `flutter run --profile`, then open DevTools (VS Code: Command Palette > "Flutter: Open DevTools").
2. **Performance** tab: record while planning a 200+ km route and opening the toolkit screens. Look for frames over 16 ms (janky) and check the named tasks `route.analyze`, `route.corridor`, `engine.recommend`, `json.decode` ran off the UI thread.
3. **Memory** tab: take a snapshot at the home screen, after planning a route, after opening the map, and after 10 minutes of live tracking. Record the heap in MB. Press "GC" before each snapshot. A steadily growing heap during live tracking means a leak.
4. **CPU profiler**: record while the Route map is open and panning.

| Device | Scenario | Janky frames (%) | Heap (MB) | Notes |
|---|---|---|---|---|
| | Plan 200 km route | | | |
| | Route map pan/zoom | | | |
| | Live journey, 10 min | | | |

## 3. Rebuilds

Enable "Track widget rebuilds" in DevTools > Flutter Inspector, then scroll History, open the toolkit and run live tracking. List widgets that rebuild every second without a visible change and report them; the likely candidates are screens watching the whole live-journey state.

## 4. Map rendering and tiles

Pan and zoom the Route map on a long route for 30 seconds. Record dropped frames and the data used (Android Settings > Network > App data usage, before and after). Note: OpenStreetMap's public tile servers are for light use; for a public release consider a commercial tile provider.

## 5. Battery test (30-60 minutes of live tracking)

Do this on each device class, ideally on a real bus ride, otherwise a fixed walk or drive:

1. Charge to 100%, close other apps, brightness fixed at 50%, screen **off** during tracking.
2. Reset stats: `adb shell dumpsys batterystats --reset`
3. Start Live journey (normal mode). Track for 45 min. Repeat on another run with **Battery saver** on.
4. Afterwards: `adb shell dumpsys batterystats --charged com.example.seatwise > batt.txt` and note the app's estimated mAh and the battery percentage drop.

| Device | Mode | Duration | Battery drop (%) | App mAh (batterystats) | GPS fixes seen |
|---|---|---|---|---|---|
| | Normal | 45 min | | | |
| | Battery saver | 45 min | | | |

Check also that progress, ETA and the arrival notification still work in Battery saver mode.

## 6. GPS always stops

For each, start Live journey, then verify the "journey in progress" notification and the location indicator (status bar) disappear:

* Tap Stop tracking.
* Arrive at the destination (mock location near the end).
* Sign out while tracking.
* Wait for the watchdog (shorten the limit temporarily in `LiveJourneyController.start` to test: 2 minutes).
* Swipe the app away from recents (the notification must not stay forever; if it does, report it).

`adb shell dumpsys location | findstr seatwise` should list no active requests afterwards.

## 7. Release build size

`flutter build apk --release --analyze-size` and record the size. Compare with the previous release.
