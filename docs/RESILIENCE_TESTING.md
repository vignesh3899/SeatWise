# SeatWise v2.1 resilience test matrix

How the app should behave when something is down. Run each row on a device and record Pass/Fail.

| # | Scenario | How to simulate | Expected behaviour |
|---|---|---|---|
| 1 | No internet at launch | Airplane mode, open app | App opens; red "You are offline" banner; History (cached by Firestore) still opens; planning shows a network error with Retry |
| 2 | Internet drops while planning | Turn airplane mode on right after tapping Find my seat | Clear error with Retry; no crash; no duplicate request on a second tap |
| 3 | Internet returns | Turn airplane mode off | Banner disappears; Retry works |
| 4 | OpenRouteService down / key wrong | Debug build with a wrong key in `dev_keys.json` | "Could not load the route" style error, Retry, no crash |
| 5 | OpenWeather down | Block `openweathermap.org` (e.g. Wi-Fi router rule) | Recommendation still works; Reliability card says weather unavailable and confidence is capped at Medium |
| 6 | Trip more than 5 days away | Pick a departure 6+ days ahead | Works; Reliability says weather unavailable (no guess) |
| 7 | Overpass busy (429/504) | Repeat Emergency stops quickly several times | Retries once, tries the mirror, then shows an error with Retry |
| 8 | OpenCelliD key missing/wrong | Remove the key (debug) | Coverage screen shows setup message or the exact provider message; no fake data |
| 9 | Firestore unreachable | Block `firestore.googleapis.com` | Community reports show a warning banner but stops/alerts from OSM still load; saved journeys from cache |
| 10 | Cloud Functions down / not deployed | Release build before deploying, or disable a function | Routing/weather/report actions show "service is unreachable" or "not configured"; nothing crashes |
| 11 | App Check rejects the request | Debug build without a registered debug token | Functions return an error; app shows a friendly message |
| 12 | Rate limit hit | Submit 4 road reports within 10 minutes | 4th shows "Too many requests. Try again in N seconds" |
| 13 | GPS signal lost | Tunnel / disable location in emulator for 60+ s | "GPS signal lost" banner; recovers when fixes return |
| 14 | GPS stream error | Toggle location off/on | Up to 3 automatic restarts, then an error with Try again |
| 15 | App killed during live journey | Swipe away the app, reopen | Banner "Your journey ... was interrupted" with Resume; Resume restarts tracking and snaps to the route |
| 16 | Phone restarts during live journey | Reboot, open app | Same as 15 (if less than 24 h later) |
| 17 | Permission denied / blocked | Deny location, then "Don't ask again" | Clear message and an Open settings button |
| 18 | Session data corrupted | (Developer) clear/garble the saved session | Nothing to resume; no crash (unit tested) |
| 19 | Sign out while tracking | Profile > Sign out | Tracking and the notification stop immediately |
| 20 | Delete account while offline | Airplane mode, try delete | Clear error; nothing partially deleted locally |
| 21 | Wrong password on delete | Enter wrong password | "That password is not correct"; nothing deleted |

Record results here:

| # | Device | Pass/Fail | Notes |
|---|---|---|---|
| | | | |
