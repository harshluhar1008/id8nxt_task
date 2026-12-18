# Field Visits: works without signal

A small Flutter app for a field agent who visits shops all day. Log a visit (with a photo of the shop front and the GPS position), see today's visits, and trust that nothing is lost when the network drops.

## Download the app

**[Download the Android APK (v1.0.0, 53 MB)](https://github.com/harshluhar1008/id8nxt_task/releases/download/v1.0.0/FieldVisits-1.0.0-release.apk)**, or see the [release page](https://github.com/harshluhar1008/id8nxt_task/releases/tag/v1.0.0). Open it on an Android phone and allow installing from this source if asked. It is signed with the debug key, for testing only.

## Demo video

**[Watch the demo (docs/demo.mp4, 1 min 46 s)](docs/demo.mp4)**, recorded on an Android phone:

| Time | What it shows |
|---|---|
| 0:00 | First launch: the app asks for location (and camera) |
| 0:07 | **Visits**, empty |
| 0:12 | **Add Visit**: shop name, outcome, changing the date, photo from the camera, GPS location, notes |
| 0:38 | Saved and synced (green ✓), with photo and coordinates on the card |
| 0:42 | No signal switched on; **Sync Status** shows Offline |
| 0:47 | A second visit logged without signal: it stays **Not synced** and the banner offers **Sync** |
| 1:18 | Signal back: **Sync Status** lists the failed upload with its error and attempts; **Retry** sends it |
| 1:22 | Both visits synced |
| 1:27 | **Date** and **Time** filters |
| 1:40 | App closed and reopened: the visits are still there |

## Requirements at a glance

| Requirement | Where it is met |
|---|---|
| Each visit shows whether it has synced | Icon on every card: green ✓ **Synced**, blue cloud **Uploading**, orange clock **Waiting**, red ! **Not synced** (the tooltip shows the error and number of tries). The cloud button on **Visits** counts unsynced visits. |
| Sync to a fake endpoint or a local stub | `FakeVisitRemoteProvider`: 0.7 s delay per upload, about 25% random failures ("Server timed out"), and the wifi icon on **Visits** to simulate no signal ("No connection"). |
| Retry when it fails | Failed visits stay on the phone as **Not synced**, with attempt count and last error. They are sent again with **Sync** (banner or pull to refresh), **Sync now** on **Sync Status**, or **Retry** on one visit. Retry is manual: see "How it works". |
| Works without signal | Every visit is saved on the phone first and survives restarts. |
| Photo of the shop front (stretch) | **Camera** / **Gallery** on **Add Visit**, thumbnail on the card. |
| Tests for the sync and retry logic (stretch) | `test/features/visits/data/visit_repository_test.dart`, plus widget tests for Sync and Retry. |

## Additional features

Beyond the requirements:

| Feature | What it does |
|---|---|
| **Location (latitude / longitude)** | When **Add Visit** opens, the phone's GPS position is read (no mobile signal needed) and shown, e.g. `21.170240, 72.831062`. **⌖** reads it again. It is saved and synced with the visit and shown on its card. If location is off, the visit can still be saved. See [Location](#location). |
| **Camera and location permission** | Asked on first launch. The app does not open until both are allowed: a screen shows which is missing and why, **Allow** asks again, and **Open Settings** appears if one was turned off for good. See [Permissions](#permissions). |
| **Visit date and time** | **Date/Time** on **Add Visit** can be changed for a visit logged later; never in the future. |
| **Date and Time filters** | **Date** button picks any day from a calendar; **Time** button shows only visits in a From–To range. |
| **Back arrow** | At the top of **Add Visit**; works like **Cancel**. |

## Run it

With a running emulator, simulator or phone:

```bash
flutter run
```

That one command also downloads the packages. On first launch the app asks for **camera** and **location**; allow both to continue. Chrome works too, without the photo buttons and without the permission screen.

It needs **Flutter 3.47 or newer** (built and tested with 3.50.3), because the Material widgets come from the standalone [`material_ui`](https://pub.dev/packages/material_ui) package. Check with `flutter --version`. On an older Flutter, `flutter run` stops with *"The current Dart SDK version is 3.x … version solving failed"*; run `flutter upgrade`, or point your editor at a 3.47+ SDK.

Tests (41, about 10 seconds, no device needed):

```bash
flutter test
```

## Try the offline behaviour

1. Tap the **wifi icon** at the top left of **Visits** to simulate *no signal* (it turns red).
2. Tap **+** and log a couple of visits. Each card shows a red **!** (not synced), and a yellow banner says how many are waiting.
3. Kill the app and open it again. The visits are still there.
4. Tap the **cloud icon** at the top right (its badge counts unsynced visits) to open **Sync Status**. It shows Online / Offline, the last sync, **Pending uploads** and **Failed uploads**, each failed visit with its error and number of attempts.
5. Turn signal back on (wifi icon). Nothing is sent yet. Tap **Sync now** to send everything, or **Retry** on one visit to send just that one. Synced cards show a green ✓.

Use the **‹ ›** arrows on **Visits** to see earlier days, or the **Date** button below them to pick any day from a calendar (up to a year back). The **Time** button next to it filters the list to a time range (for example 2:00 PM – 6:00 PM); it stays on when you change day, and its **✕** clears it. The filters only change what the list shows: the unsynced badge, **Sync Status** and **Sync** still cover every visit.

## Logging a visit later

**Date/Time** on **Add Visit** starts at now. Tap it to pick another date and time, for a visit logged after leaving the shop. It can go back up to a year but never into the future; a future time is set back to now, and the repository enforces the same rule. After saving, **Visits** shows the day the visit belongs to. The back arrow at the top works like **Cancel**: nothing is saved.

## Shop-front photo

On **Add Visit**, tap **Camera** or **Gallery** to attach one photo (**Retake** replaces it, **✕** removes it). The card on **Visits** then shows a small thumbnail.

- The photo is copied into the app's own documents folder (`visit_photos/`), because the picker's file is temporary and the OS may delete it. The visit stores that path.
- It is resized to at most 1280 px at 75% JPEG quality, so it stays small on the phone and on a weak connection.
- If the form is left without saving, or the photo is replaced or removed, the copy is deleted.
- If the camera or gallery can't be opened (for example, permission denied), the form says so and nothing else changes.
- Camera permission is asked when the app starts (see Permissions below).

Even with signal, the fake server fails about 25% of requests, so some visits will show **Not synced** until you tap **Sync**.

## Location

When **Add Visit** opens, the app reads the phone's GPS position (GPS works without mobile signal). The **Location** row shows the latitude and longitude, for example `21.170240, 72.831062`. The accuracy reported by the phone is saved with the visit but not shown. **⌖** reads it again. If location is off or doesn't answer within 20 seconds, the row says why; the visit can still be saved, without a position. The position is stored and synced with the visit and shown on its card.

## Permissions

The app needs **camera** (shop-front photo) and **location** (visit position), and does not open without them:

- On first launch it asks for both right away.
- If one is refused, a screen explains why each is needed, shows which is missing, and **Allow** asks again.
- If one was turned off for good ("Don't ask again", or refused on iOS), the button becomes **Open Settings**. When you come back from Settings the app checks again and opens.

Permission texts: `android/app/src/main/AndroidManifest.xml` and `ios/Runner/Info.plist`. On iOS, `ios/Podfile` enables only these two in `permission_handler`. Android builds against API 37 (`compileSdk`), which `permission_handler` requires; `targetSdk` and `minSdk` are Flutter's defaults.

## Local database

Visits are stored in **Hive** ([`hive_ce`](https://pub.dev/packages/hive_ce))

- One box, `visits`, with one entry per visit, keyed by the visit id. Each entry is a plain map (shop, outcome, note, time, sync status, attempts, last error, photo path, location), so no generated adapter code is needed.
- Saving writes only the visits that changed (for example one status change from Waiting to Synced) and deletes visits that are gone.
- Photos are not in the database: they are image files in the app's documents folder, and the visit stores the path.
- Versions before Hive kept visits in SharedPreferences. On first launch those are moved into Hive once, then removed from SharedPreferences.
- Tests use an in-memory store for the app logic, and `hive_visit_local_provider_test.dart` checks the Hive store itself against a real database in a temporary folder.

## How it works

```
VisitsPage / LogVisitPage / SyncStatusPage   (widgets)
        │
VisitsBloc / LogVisitCubit  (screen state)
        │
VisitRepository             (the source of truth + sync engine)
   ├── VisitLocalProvider   (Hive database, one entry per visit)
   └── VisitRemoteProvider  (FakeVisitRemoteProvider: latency, failures, offline switch)
```

The rules the repository keeps:

- **Phone first.** A visit is written to local storage before anything touches the network. If that write fails, the form says so and keeps what the agent typed.
- **Every status change is persisted.** Each visit carries `pending`, `syncing`, `synced` or `failed`, plus attempt count and last error, so a restart never loses state.
- **No automatic retry: the agent taps Sync.** A new visit is sent once, right after it is saved. If that fails, it stays **Not synced**. Nothing is re-sent on a timer, on app start, on returning to the app, or when signal comes back. Only the **Sync** button (banner or Sync status screen) or pull to refresh sends unsynced visits again. Saving a new visit sends only that visit, not older failed ones.
- **No duplicates.** Visit ids are generated on the phone, and the server treats an upload as idempotent on that id. A visit that was mid-request when the app died goes back to waiting and is sent again on the next Sync, which is safe for the same reason.
- **One sync at a time.** Rounds never overlap, so a visit is never in flight twice. Disk writes are serialized and always save the latest state. This fixed a real bug where two quick saves could overwrite each other; there is a test for it.

The list shows one day at a time (today by default), but the "not synced" count, **Sync Status** and **Sync** cover every day, so an unsynced visit from yesterday is never hidden or dropped.

## Project layout

```
lib/
├── core/                         # shared: constants, errors, permissions, theme, utils, widgets
│   └── widgets/                  # LoadingView, EmptyView, ErrorView
├── features/visits/
│   ├── data/
│   │   ├── models/               # Visit (toJson / fromJson), SyncStatus, VisitOutcome
│   │   ├── providers/            # local (Hive), remote (fake API), photo, location (GPS)
│   │   └── repositories/         # VisitRepository: storage + sync
│   └── presentation/
│       ├── bloc/                 # VisitsBloc (list screen)
│       ├── cubit/                # LogVisitCubit (form submit)
│       ├── pages/                # VisitsPage, LogVisitPage, SyncStatusPage
│       └── widgets/              # SyncBanner, VisitTile, SyncStatusBadge, ...
├── injection_container.dart      # get_it wiring
├── app.dart                      # MaterialApp, global providers
└── main.dart
```

## Tests

`test/features/visits/data/visit_repository_test.dart` covers the sync logic with `fake_async`, so time is simulated:

- a new visit is saved, then synced, and the synced status is on disk
- a failure is kept as `failed` and is not retried on its own, even after signal returns and time passes
- the Sync button sends failed visits
- saving a new visit does not re-send older failed ones
- unsynced visits survive a restart and wait for Sync (nothing is sent on launch)
- a visit stuck in `syncing` when the app died goes back to waiting, and Sync sends it
- uploads never run in parallel and each visit is sent exactly once
- **Retry** on one visit sends only that visit; the others are not tried again
- each failed attempt is counted, and the last error is kept
- the photo path is saved with the visit and survives sync and a restart
- the GPS position is saved with the visit and survives sync and a restart
- if the phone can't save, nothing is sent and the caller gets an error

Bloc tests (`bloc_test`) cover the loading → error state, the offline → Sync flow, and the form cubit's success and failure. Widget tests cover the empty state, form validation and Cancel, logging a visit with and without signal, **Sync Status** with **Sync now** and per-visit **Retry**, the date arrows, the calendar and time filter, changing the visit date, the back arrow, attaching, removing and failing to take a photo (with a fake camera), and reading the GPS position, including an error and **⌖** to retry (with a fake GPS).

`test/features/visits/data/hive_visit_local_provider_test.dart` checks the Hive database: visits read back after reopening it, one entry per visit and only changed visits written, deleted visits removed, and the one-time move from SharedPreferences.

`test/core/permission_gate_test.dart` covers the permission screen: already allowed, allowed on first ask, one refused then **Allow** again, and turned off for good then **Open Settings** and coming back.

## How I checked my work

- `flutter analyze` reports no issues, and all 41 tests pass with `flutter test`.
- Built and ran the debug app on Android with Flutter 3.50.3 (`flutter build apk --debug`).
- The tests found real bugs, which are now fixed and stay covered:
  - two quick saves could overwrite each other on disk, losing a visit (fixed by serializing writes);
  - on a 360 px wide phone the filter row under the date overflowed.
- Widget tests run on a 360 × 800 phone-sized screen, so layout problems on small phones show up as failures.
- The sync tests use simulated time (`fake_async`), so "nothing is retried on its own" is checked over minutes of fake time, not by waiting.
- When the form got longer, a test showed that an agent who scrolls down and taps **Save** with the shop name empty could not see the error. **Save** now scrolls back up to it.
- Not covered by automated tests: the real camera, gallery, GPS and system permission dialogs (tests use fakes), and the iOS build. Those I'd check by hand on a phone before shipping.

## One thing I'd change

**Sync without waiting for the agent to tap Sync.** I made retry manual so the agent is always in control and the behaviour is easy to test. But that means a visit can stay on the phone all day if the agent forgets to tap Sync, and that's the data the office needs. I'd retry failed uploads automatically a few times with a growing wait (for example 5 s, 30 s, 2 min), sync when `connectivity_plus` reports the network is back, and use `workmanager` to sync in the background even if the app is closed. The Sync and Retry buttons would stay, for when the agent wants it done now.

## Other things I'd do next

1. **Query by date in the database.** Hive loads every visit into memory at start, which is fine for months of visits. For years of history I'd index visits by day (or move to SQLite with `drift`) and load only the days being viewed.
2. **Batch uploads.** Send all pending visits in one request instead of one call each.
3. **Handle permanent failures.** Today a visit the server rejects (e.g. a `4xx` validation error) fails again on every Sync. It should be flagged so the agent can fix the visit.
4. **Edit or delete a visit before it syncs.**
