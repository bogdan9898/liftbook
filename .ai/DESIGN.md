# Liftbook: design notes

Design notes from the work of Bogdan and Lucifer, started 2026-12-01. This file records what
was decided, what was rejected and why, how things are tested, and where the work stopped.
The README describes the app for users (features, how to use it, build, file format); this
file is for whoever continues the work. **Start with section 6 (Status).**

---

## 1. The app in one paragraph

A personal gym tracker for Bogdan's own Android phone. One **session** per gym day; a session
holds the **machines** trained that day, each with any number of **sets** (reps × kg). Per
machine it shows progress by day, week or month. It also tracks **body weight** (one weigh-in
per day, averages per week/month/year), shows the **energy lifted** for fun, and protects the
data: typed confirmation on every delete, Undo, a 30-day **Recently deleted** bin, automatic
backups and JSON export/import. Offline, no account, no server.

---

## 2. Technical decisions

### 2.1 Flutter APK, not a PWA (2026-12-01)
Android only, installed on one phone. Bogdan picked a native APK over a web app.

### 2.2 Stack
- Flutter 3.50.1 (Dart 3.14), Material 3. In this Flutter version Material is the package
  `material_ui` (`import 'package:material_ui/material_ui.dart'`), not `flutter/material`.
- Packages approved by Bogdan: `drift` (+ `drift_flutter`, SQLite with typed queries and
  streams), `fl_chart`, `fuzzy` (machine search), `dynamic_color` (Material You; orange
  `#E8590C` fallback). **Ask Bogdan before adding any other package.**
- Done without packages on purpose:
  - File save/open for backups: Android's document dialogs (`ACTION_CREATE_DOCUMENT` /
    `ACTION_OPEN_DOCUMENT`) from Kotlin in `MainActivity.kt`, method channel
    `liftbook/files` (`saveText`, `openText`; files over 50 MB are refused).
  - Monday-first date pickers: a `MaterialLocalizations` delegate in `lib/ui/app.dart`
    (Flutter's English texts with `firstDayOfWeekIndex = 1`), instead of
    `flutter_localizations`.
  - Automatic backups are stored in the database (`saved_backups`), so no `path_provider`.

### 2.3 Database (drift), schema versions
| Version | Added |
|---|---|
| 1 | `machines`, `sessions` (unique day), `entries` (machine in a session, unique per session), `workout_sets` |
| 2 | `body_weights` (unique day, kg > 0) |
| 3 | `trash_items` (Recently deleted), `saved_backups` (automatic backups) |

Migrations are in `AppDatabase.migration.onUpgrade`; `test/database_test.dart` upgrades a
hand-written version-1 database. Foreign keys are turned on in `beforeOpen` (cascading
deletes). After changing tables: `dart run build_runner build`.

### 2.4 Signing and releases (2026-12-16)
- Release builds are signed with the release key; **never** the debug key (an APK signed with
  another key can't update the installed app without uninstalling it and losing its data).
  Without the key, `flutter build apk --release` stops with an error.
- The key lives outside the repo in `~/dev/android-signing/`: `liftbook-release.jks` (PKCS12,
  alias `liftbook`, RSA 4096, valid until 2054) and `liftbook-release.properties` (the
  password Lucifer generated; never print it). `android/key.properties` (git-ignored) holds
  one line pointing to that properties file. Certificate SHA-256 is in the README. Bogdan
  backs up that folder himself.
- APK: **arm64-v8a only** (`--target-platform android-arm64`, ~21 MB; Bogdan chose it over the
  59 MB universal APK). Note: a plugin still adds a small `libdartjni.so` for armeabi-v7a and
  x86_64, so a 32-bit phone would install the APK and crash; accepted.
- The GitHub repo is **private**; releases are only visible to Bogdan.
- Release steps: README, "Releasing a new version". Also: run the tests, check the APK with
  `apksigner verify --print-certs`, download the asset back with `gh release download` and
  compare SHA-256, install on the phone with `adb install -r` (an update keeps the data).

---

## 3. Product decisions

Dates are when Bogdan decided.

- **Units and calendar:** kg only. Weeks start on Monday everywhere (stats, calendar, date
  pickers since 1.0.1).
- **Stats per machine** (2026-12-01): by day/week/month, a heaviest-weight line chart and the
  best set per period (heaviest weight, most reps with it). Volume and set totals were removed
  from the stats screen on Bogdan's request; totals stay on the sessions list and session
  screen. Tapping a chart point pins its value.
- **Energy lifted** (2026-12-01): every rep lifts the weight 0.5 m; comparisons only with
  sourced numbers (AA battery and phone battery were dropped as unverifiable).
- **Calendar** (2026-12-16): month grid as a `PageView` that follows the finger; the height
  blends between 5- and 6-week months, the neighbouring month fades; arrows and "This month"
  slide the same way; months after the current one can't be reached.
- **Backup file** (2026-12-16): JSON only (no CSV), readable layout (one machine per line,
  one line per machine with its sets per session, one line per body weight). Format 2 adds
  `bodyWeight`; format 1 files still import. Import **replaces all data** (no merge); machine
  ids are kept, so export → import → export gives the same file.
- **Body weight** (2026-12-16): its own third tab; **one weigh-in per calendar day**; Day /
  Week / Month / Year, where week/month/year show the average of the days weighed (with day
  count and min–max). Always one decimal ("81.0 kg"). Chart: last 30 days or 12 periods, y
  axis fitted closely. Machine stats did not get "Year" (not asked).
- **"+ Weight" always adds** (bug fix 2026-12-16): it defaults to today, any past day can be
  picked (for weights noted on paper), and it never changes another day; a day that has a
  weight gets it replaced after a "Replaces … kg" note. Editing a day (tap in the list) keeps
  its date fixed. Before the fix the button turned into "Today's weight", opened today in
  edit mode, and picking another date *moved* today's weight away.
- **Deleting** (2026-12-16, Bogdan's requirement): **every** delete (set, body weight,
  machine in a session, session, machine, delete-for-good in the bin) needs typing `delete`;
  replacing all data (import, restore) needs typing `replace`. Every delete first saves what
  it removes in `trash_items` (30 days), Undo restores right away, Recently deleted restores
  later. Restoring matches machines by **name** and sessions by **day** (not ids), so it works
  after an import or when the session was deleted too; a body weight is not restored over one
  logged since (`RestoreConflict`). The app has no delete path that skips the bin.
- **Automatic backups** (2026-12-16): one per day (last 7 kept) and a safety copy before every
  import or restore (last 5 per kind), each restorable or exportable; Undo after an import or
  restore puts the copy back. They live in the app's database, so uninstalling or clearing
  the app's data removes them: **Bogdan approved this gap** (the plan is to never lose the
  signing key, so updates install over the app).

---

## 4. How Lucifer tests things

- **Toolchain** is not on Bogdan's PATH; export per command:
  `PATH=/home/bogdan/dev/tools/flutter/bin:$PATH ANDROID_HOME=/home/bogdan/dev/tools/android-sdk JAVA_HOME=/usr/lib/jvm/java-17-openjdk`.
  adb is `$ANDROID_HOME/platform-tools/adb` (no system android-tools, on purpose).
- **Before each commit:** `dart format lib test`, `flutter analyze` (must be clean),
  `flutter test` (63 tests on 2026-12-16; run with `--timeout 60s` so a hung widget test
  fails instead of hanging).
- **Widget tests with the database:** drift futures never finish on the test's fake clock.
  Run database calls in `tester.runAsync`, and let real time pass before `pumpAndSettle`
  (see `_settle` in `test/weight_form_test.dart`). After `enterText`, `pump()` once before
  tapping a button that the text enables.
- **On the phone:** Bogdan's Nothing Phone (1), Android 15, 1080×2400, over USB (no emulator).
  Drive it with `adb exec-out screencap -p` and `adb shell input tap/text`. Swipes must start
  at x ≤ 800 (the system takes swipes from the right edge). The phone's stay-awake setting is
  normally `15`: after `svc power stayon true`, restore it with
  `settings put global stay_on_while_plugged_in 15`.
- **Two apps:** the real **Liftbook** (`dev.bogdan.liftbook`, release key) holds Bogdan's real
  data; never put test data in it. The debug build is **Liftbook (dev)**
  (`dev.bogdan.liftbook.debug`, own data, debug key). Since 2026-12-16 Bogdan wants the dev
  app **not** installed: install it only for a check and uninstall it afterwards. Its
  database can be read with `run-as dev.bogdan.liftbook.debug` (`app_flutter/liftbook.sqlite`);
  the release app's data can't.
- **Files on the phone:** test files written to Downloads must be removed afterwards. Delete
  them through the media provider (`content delete --uri content://media/external/file
  --where "_id IN (…)"`) so the file picker doesn't keep stale entries.

---

## 5. Where things are

- `lib/data/`: tables and queries (`database.dart`), backup file (`backup.dart`), Recently
  deleted (`trash.dart`), automatic backups (`saved_backups.dart`).
- `lib/logic/`: stats and body-weight grouping, calendar grid, energy, search, formatting.
- `lib/ui/`: screens and dialogs; `widgets.dart` has `confirmTyped` (typed confirmation)
  and `showDeleted` (the Undo message).
- `android/app/src/main/kotlin/dev/bogdan/liftbook/MainActivity.kt`: file dialogs.
- `android/app/build.gradle.kts`: release signing, debug app id suffix `.debug`.

---

## 6. Status

**Where we stopped (2026-12-16):** **v1.0.1 is released** (tag `v1.0.1` on `f666dc6`,
versionCode 2) and installed on Bogdan's phone as an update over 1.0.0. Nothing is in
progress and nothing is promised; the next session starts with whatever Bogdan asks for.

Done:
1. [x] Machines, sessions, sets, per-machine stats, fuzzy search (2026-12-01).
2. [x] Month calendar, Material You colors, energy lifted page, README with screenshots
   (2026-12-01).
3. [x] Calendar swipe animation (2026-12-16).
4. [x] JSON backup export/import (2026-12-16).
5. [x] Body weight tab (2026-12-16), "+ Weight" fix (2026-12-16).
6. [x] Delete protection: typed confirmation, Undo, Recently deleted, automatic backups
   (2026-12-16).
7. [x] Release key, signed arm64 APK, GitHub releases v1.0.0 and v1.0.1 (2026-12-16).
8. [x] Monday-first date pickers (v1.0.1).

---

## 7. Ideas (not decided; ask Bogdan before doing any)

- "Year" grouping for machine stats too.
- Change versus the previous period in the body-weight list (e.g. "−0.3 kg").
- "Save and add another" in the weight dialog, for typing in many paper notes in a row.
- Check whether Android's own cloud backup (Auto Backup) covers the app's database; not
  verified.
- The README screenshots (2026-12-01) predate the Weight tab and the new menu.
