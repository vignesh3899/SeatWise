# SeatWise v2.1 security guide

## What changed and why

| Risk found in v2 | v2.1 fix |
|---|---|
| Provider API keys (OpenRouteService, OpenWeather, OpenCelliD) shipped inside the APK via the bundled `.env` | Release builds never hold keys. They call Cloud Functions (`orsRoute`, `weatherProxy`, `towerCount`) that keep the keys as Firebase secrets. Debug builds use keys passed with `--dart-define-from-file`, which are never bundled. |
| Community-report document ids started with the author's Firebase UID, so anyone could link reports to a person | Reports are written only by Cloud Functions. Route reports get a random id; crowd reports get a keyed-hash id derived from (user, stop) with a server secret, so nobody can trace or link them. No document contains a user id. |
| Reports stored the reporter's exact GPS position | The server rounds positions to about 220 m before storing and discards the exact position. |
| Clients could write reports directly (spam, fake data, bad types) | Firestore rules deny all client writes to reports. Functions validate every field, strip links and phone numbers, and rate limit each user. |
| Journey ownership could be edited | Journey updates are denied by the rules (the app never edits a saved journey), so `userId` can never be reassigned. |
| No way to delete an account and its data | Profile > Delete account and data: re-enter password, then `deleteUserData` removes journeys, feedback, profile, community reports and rate-limit records, then the sign-in account. |
| Trusted contacts could be copied into Android cloud backups | `backup_rules.xml` and `data_extraction_rules.xml` exclude the SharedPreferences file from cloud backup and device transfer. |
| Any app could call the backend | Every function enforces Firebase App Check (Play Integrity on Android) and a signed-in user. |

## Cost: Blaze plan required (paid plan)

Cloud Functions, Secret Manager and the scheduled clean-up need the **Blaze (pay-as-you-go)** plan. A billing account is required. For an app of this size, usage normally stays inside the monthly free allowances, but that is not guaranteed. **Set a budget alert**: Google Cloud Console > Billing > Budgets & alerts, for example 5 USD with alerts at 50% and 100%.

Play Integrity API (App Check) has a free daily quota that is enough for normal use.

Without Blaze the app still works for plain seat recommendations in debug builds (using local keys), but release builds, community reports, account deletion and the proxies will not.

## One-time setup (do in this order)

1. **Upgrade the Firebase project to Blaze** and add a budget alert (above).
2. **Rotate your API keys.** The old keys were bundled in every APK you installed or shared, so treat them as exposed: create new keys at OpenRouteService, OpenWeather and OpenCelliD, then delete the old ones.
3. **Install tools:** Node.js 22, then `npm install -g firebase-tools`, then `firebase login`.
4. **Set the secrets and deploy** (guided script):
   `powershell -ExecutionPolicy Bypass -File .\scripts\deploy_backend.ps1`
   It runs the function tests, asks for each secret, then deploys rules, indexes and functions.
   `REPORT_SALT` must be a long random string (at least 16 characters; 32+ recommended). Never change it after launch, or crowd-report de-duplication restarts.
5. **Set up App Check:**
   1. Firebase console > App Check > Apps > your Android app > **Play Integrity** > Save. This needs the app to be linked to a Google Play app and your SHA-256 certificate fingerprints added in Project settings.
   2. For debug builds: run the app once, copy the **debug token** printed in the Android log (search `DebugAppCheckProvider`), and add it under App Check > Apps > Manage debug tokens.
   3. Watch App Check > APIs metrics for a few days. When most requests are verified, click **Enforce** for Cloud Firestore too. (Functions already enforce App Check in code.)
6. **Remove secrets from `.env`.** Delete `OPEN_ROUTE_API_KEY`, `OPEN_WEATHER_API_KEY` and `OPENCELLID_API_KEY` from your `.env`. Keep it for non-secret settings only. For local debugging create `config/dev_keys.json` from `config/dev_keys.example.json`.
7. **Restrict the Firebase API key** (the one in `google-services.json`): Google Cloud Console > APIs & Services > Credentials > the Android key > Application restrictions: Android apps > add `com.example.seatwise` and your SHA-1.
8. **Optional TTL policies** (a second safety net; the daily purge already runs):
   `powershell -ExecutionPolicy Bypass -File .\scripts\enable_ttl.ps1`

## Provider-side quotas and restrictions

SeatWise also limits each user in code (table below), but you should cap usage at each provider so a mistake or attack can never exhaust your free tier or run up a bill:

| Provider | What to do in its dashboard |
|---|---|
| OpenRouteService | Use a dedicated key for the server only. Check the daily and per-minute limits of your plan and keep the server-side rate limit below them. |
| OpenWeather | Use a dedicated key for the server only. The free plan has a per-minute and per-month call cap; the forecast and current calls are cached by the app. |
| OpenCelliD | Dedicated server key. The free tier has a daily request limit; the app makes at most 8 calls per route and caches for 24 h. |
| Google Cloud (Firebase) | Budget alerts (above). Restrict the Android API key to your package and SHA-1. |

Provider dashboards change; if an option above is not available on your plan, rely on the server-side rate limits and on rotating the key if you ever suspect misuse.

## Server-side limits (per signed-in user)

| Action | Limit |
|---|---|
| Road reports | 3 per 10 min and 15 per day |
| Crowd reports | 10 per 10 min and 60 per day |
| Flags | 20 per hour |
| Routing / weather / towers proxies | 60 / 240 / 60 per hour |
| Recommendation function | 30 per hour |
| Account deletion | 3 per hour |

Hitting a limit returns a clear "try again in N seconds" message.

## What the rules allow

See `firestore.rules`. In short: a user can read and write only their own profile, journeys and feedback, with strict field checks; reports are read-only; everything else is closed.

## Test the rules (Firebase Emulator Suite)

```
cd firestore-tests
npm install
npm run test:emulator
```
This needs Java and the Firebase CLI; the CLI downloads the Firestore emulator on first run. The suite covers signed-out access, cross-user access, invalid fields, ownership changes, feedback limits, read-only reports and the server-only collections. **These tests were written but could not be run in the environment where v2.1 was built. Run them before relying on the rules.**

## Verify the deployment

1. `powershell -ExecutionPolicy Bypass -File .\scripts\verify_backend.ps1` lists the functions and their runtime (`nodejs22`).
2. Open the app (debug build, signed in) and plan a journey: this exercises `orsRoute` and `weatherProxy`.
3. Open Journey toolkit > Night & road alerts, submit a report, and check Firestore > `route_reports`: the new document must have **no user id** and a position ending in an even multiple of 0.002.
4. Firestore > `report_owners` should hold your uid and the report id (server-only, invisible to the app).
5. Profile > Delete account and data (use a throwaway account): its journeys, feedback, profile and reports disappear, and the user disappears from Authentication.

## Known limits (be honest with users)

* Rate limits are per signed-in account, not per device or IP. Someone with many accounts could submit many reports; App Check and flagging reduce this, but no free system fully prevents it.
* Moderation is community flagging (3 flags hide a report). There is no admin review queue.
* Report positions are rounded to about 220 m, not hidden entirely: the report still says roughly where the issue is.
* Play Integrity works for apps distributed through Google Play (including internal testing). Sideloaded release builds can fail App Check.
