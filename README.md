# Liftbook

Personal gym tracker for Android: log sets, reps and weight per machine, and see your progress by day, week and month. Also tracks your body weight.

<p align="center">
  <img src="docs/screenshots/sessions.png" width="300" alt="Sessions tab: month calendar with training days highlighted, total energy lifted, and the month's sessions">
  &nbsp;&nbsp;
  <img src="docs/screenshots/stats.png" width="300" alt="Machine stats: weekly heaviest-weight chart and the best set of each week">
</p>

Liftbook is a small offline app. Everything is stored on the phone in a local database. There is no account, no server and no internet access.

## Features

- **Machines.** Keep a list of the machines you use. Add, rename or delete them. Every machine has a category: **Cables**, **Weight** or **Dumbbells**.
- **Fuzzy search.** Find a machine by name or category, even with typos or with the words in another order. `presss` finds *Chest press* and *Leg press*, `dumbels` finds every dumbbell exercise, and `press chest` finds *Chest press*.
- **Sessions.** Each day at the gym is one session. A session holds the machines you trained that day, and each machine holds as many sets as you did.
- **Training calendar.** The Sessions tab shows a month calendar (weeks start on Monday) with your training days highlighted. Below it are that month's sessions, newest first, with the month's total volume. Swipe to change month: the calendar follows your finger, the next month slides in, and the calendar grows or shrinks to fit that month's weeks. The arrows slide it the same way.
- **Sets.** A set is a number of reps and a weight in kg. Add, edit or delete sets.
- **Quick logging.** A new set is prefilled with your last set on that machine, so a repeat set is one tap on **Save**. The **+**/**−** buttons change reps by 1 and weight by 2.5 kg.
- **Stats per machine.** Tap a machine to see your progress, grouped by **day**, **week** (Monday to Sunday) or **month**:
  - **Heaviest weight**: a line chart of the most kg lifted in a single set.
  - **History**: the best set of every period, for example *55 kg × 8*: the heaviest weight and the most reps done with it. So 55 kg × 5 and later 55 kg × 10 show as progress. Tap a day to open that session.
- **Body weight.** The **Weight** tab logs what you weigh, once per day. See every day, or the **average per week, month or year**, as a chart and a list. Each week, month or year also shows how many days were weighed and the lowest and highest weight.
- **Energy lifted, for fun.** The Sessions tab shows how much energy you've lifted in all sessions, for example *606 kJ*. Tap it for a page that explains what a joule is and how the number is estimated: every rep lifts the weight about 0.5 m. It also puts the number in perspective with everyday examples: lifting a car, carrying a person up a building, boiling water, lighting a bulb, running a kettle, and bananas' worth of food energy.
- **Totals everywhere.** The sessions list shows machines, sets and total volume per day. A session shows the total of each machine and of the whole day.
- **Nothing gets lost by accident.**
  - Every delete (a set, a weight, a machine in a session, a session, a machine) asks first, says what goes with it, and only works after you **type `delete`**. Replacing all data (import, restore) needs **`replace`**.
  - Right after a delete, **Undo** puts it back.
  - **Recently deleted** keeps everything deleted for **30 days**, to restore later.
  - **Automatic backups**: a copy of all data every day (the last 7 are kept) and before every import or restore (the last 5 of each), each of which can be restored or exported to a file.
- **Backup to a file.** Export all machines, sessions, sets and body weights to a readable JSON file, and import it again, for example on a new phone. You pick where the file goes with Android's own file dialog (Downloads, Google Drive, ...), so the app needs no storage permission.
- **Your phone's colors.** On Android 12 and newer the app uses the phone's Material You colors, taken from the wallpaper or the colors chosen in Android's settings. Older phones get an orange theme. Light and dark follow the phone's setting.

## How to use

1. **Add your machines.** Open the **Machines** tab and tap **+ Machine**. Enter a name, for example *Lat pulldown*, pick a category and tap **Save**. You can also add machines later, straight from a session.
2. **Start a session at the gym.** On the **Sessions** tab, tap **Start today**. If today already has a session, the button says **Today's session** and opens it.
   - In the calendar, tap a highlighted day to open its session. Tap any other past day to log a session on that day; the app asks first.
   - Swipe the calendar or use **‹** **›** to change month. **This month** jumps back to the current month.
3. **Log a machine.** In the session, tap **+ Machine** and pick the machine. Use the search box, or **New machine** if it isn't in your list yet. The set dialog opens right away: enter reps and weight and tap **Save**.
4. **Log more sets.** Tap **+ Add set** under the machine. The dialog starts with the values of the previous set.
5. **Fix mistakes.**
   - Tap a set to edit it, or the bin icon to delete it.
   - **✕** on a machine removes it from that session.
   - The **⋮** menu of a session can change its date or delete it.
6. **See your progress.** Tap a machine, either in the **Machines** tab or on its card in a session. Switch between **Day**, **Week** and **Month**. Tap a point on the chart to see its best set; tap it again to hide it.

Machines are edited or deleted from the **⋮** menu in the machine list, or with the icons at the top of a machine's stats.

### Deleting and getting things back

- Every delete asks first. Type `delete` in the box to enable the button; this makes a stray tap harmless.
- After deleting, a message offers **Undo** for a few seconds.
- Later, open **⋮ → Recently deleted** in the **Sessions** tab. It lists everything deleted in the last 30 days: tap **Restore** to put it back, or the bin to delete it for good (also after typing `delete`). **Empty** clears the list. After 30 days items are removed by themselves.
- Restoring puts things back where they were, matching machines by name and sessions by day. If the session or machine was deleted too in the meantime, it is created again; if it exists again, the restored machines and sets are added to it. A body weight is not restored over a weight logged on that day since: delete that one first.

### Body weight

1. Open the **Weight** tab and tap **+ Weight**. Enter your weight (the **+**/**−** buttons change it by 0.1 kg) and tap **Save**. It is logged for today. Tap the date to log a past day instead, for example to type in weights noted on paper: **+ Weight** only ever adds, it never changes another day.
2. One weight per day: if the picked day already has one, the dialog says **Replaces 81.1 kg logged that day**, and saving replaces it.
3. Choose **Day**, **Week**, **Month** or **Year**:
   - **Day** shows each weigh-in. The chart shows the last 30.
   - **Week** (Monday to Sunday), **Month** and **Year** show the average of the days weighed in that period, for example *81.4 kg, average of 5 days, 80.9–82.1 kg*. The chart shows the last 12.
4. In **Day**, tap a weight to change it or **Delete** it (with **Undo**). Its date stays the same; to put a weight on another day, delete it and add it again.

### Backup

In the **Sessions** tab, open the **⋮** menu:
- **Export backup** asks where to save `liftbook-YYYY-MM-DD.json` and writes all your data to it, body weights included.
- **Import backup** asks for a backup file and shows what it holds. After you type `replace`, it **replaces all data** in the app with the file's data. A copy of the data it replaced is kept in **Automatic backups**, and **Undo** right after puts it back. A file that isn't a valid backup is refused with the reason, and nothing changes.
- **Automatic backups** lists the copies the app made by itself: one a day (the last 7) and one before each import or restore (the last 5 of each). Each can be restored (type `replace`; your current data gets the same safety copy) or exported to a file. These copies live inside the app, so uninstalling it or clearing its data removes them: export a file now and then to keep one outside the phone's app storage.

The file is plain JSON: one machine per line, for each session one line per machine with its sets, and one line per body weight:

```json
{
  "app": "Liftbook",
  "format": 2,
  "exported": "2026-12-16T21:16:00.000",
  "machines": [
    {"id": 1, "name": "Lat pulldown", "category": "cables"},
    {"id": 7, "name": "Bicep curl", "category": "dumbbells"}
  ],
  "sessions": [
    {
      "day": "2026-09-07",
      "machines": [
        {"machine": 1, "sets": [{"reps": 10, "kg": 40}, {"reps": 5, "kg": 42.5}]},
        {"machine": 7, "sets": [{"reps": 11, "kg": 10}]}
      ]
    }
  ],
  "bodyWeight": [
    {"day": "2026-09-07", "kg": 82.4},
    {"day": "2026-09-08", "kg": 82.1}
  ]
}
```

`"machine"` refers to a machine's `"id"` in the same file. Categories are `cables`, `weight` or `dumbbells`. Sessions and body weights are oldest first, and machines and sets keep the order they were logged in. Backups from before body weight tracking (`"format": 1`, no `"bodyWeight"`) can still be imported.

## Install

Download the APK from the [latest release](https://github.com/bogdan9898/liftbook/releases/latest) on the phone and open it. Android asks once to allow installing apps from the browser or file manager you opened it with. Updates install over the app and keep its data.

The APK is built for 64-bit ARM phones (`arm64-v8a`), which is nearly every Android phone of the last years.

## Build

You need the [Flutter SDK](https://docs.flutter.dev/get-started/install) (3.50 or newer), the Android SDK and JDK 17. Connect the phone with USB debugging turned on.

```sh
flutter pub get
dart run build_runner build      # only after changing the tables: regenerates lib/data/database.g.dart

# Development: installs "Liftbook (dev)" (dev.bogdan.liftbook.debug) with hot reload.
# It has its own data, so testing never touches the real app's data.
flutter run

# The real app: "Liftbook" (dev.bogdan.liftbook), signed with the release key
flutter build apk --release --target-platform android-arm64
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

Run the tests with `flutter test`.

### Signing

Android only installs an update over the app if it is signed with the same key, so release builds are always signed with the release key and never with the debug key: without the key, `flutter build apk --release` stops with an error.

The key lives outside the repository, in a folder of its own:
- `liftbook-release.jks`: the keystore (PKCS12, alias `liftbook`).
- `liftbook-release.properties`: `storeFile=liftbook-release.jks`, `keyAlias`, `storePassword` and `keyPassword`.

`android/key.properties` (not in git) points to it with one line:

```properties
signing=/path/to/liftbook-release.properties
```

**Back up that folder.** If the key is lost, a new version can only be installed after uninstalling the app, which deletes its data (export a backup first).

Release certificate SHA-256: `2D:8A:3F:00:94:55:CD:38:64:E1:69:A4:A1:D6:BD:2B:E4:7E:7D:A2:66:D4:0F:CA:4D:D2:CC:69:E6:65:75:EA`

### Releasing a new version

1. Raise `version` in `pubspec.yaml` (for example `1.0.1+2`: the number after `+` must go up every time).
2. Build: `flutter build apk --release --target-platform android-arm64`.
3. Tag the commit (`v1.0.1`), push the tag, and attach the APK as `liftbook-1.0.1.apk` to a GitHub release.

## How it's built

- [Flutter](https://flutter.dev) with Material 3, Android only.
- [drift](https://pub.dev/packages/drift): an SQLite database with typed queries. Screens update by themselves when data changes.
- [fl_chart](https://pub.dev/packages/fl_chart): the heaviest-weight and body-weight charts.
- [fuzzy](https://pub.dev/packages/fuzzy): fuzzy search, a Dart port of Fuse.js.
- [dynamic_color](https://pub.dev/packages/dynamic_color): the phone's Material You colors.
- Backup files are saved and opened with Android's document dialogs, from a few lines of Kotlin in `MainActivity.kt` (no extra package).

```
lib/
  data/       database tables and queries, backup file, recently deleted, automatic backups
  logic/      stats and body-weight grouping, calendar, energy estimate, search, formatting
  ui/         screens and dialogs
test/         database, backup, recently deleted, logic and dialog tests
```

The database has seven tables:
- **machines**: name and category.
- **sessions**: one row per day.
- **entries**: a machine in a session.
- **workout_sets**: reps and kg of each set in an entry.
- **body_weights**: one row per day with your weight in kg (schema version 2).
- **trash_items**: Recently deleted. Each row holds the deleted rows as JSON, together with the session and machine they belonged to, so they can be restored even if those are gone (schema version 3).
- **saved_backups**: the automatic backups, each the backup file's JSON (schema version 3).

Older databases get the newer tables when the app updates. Deleting a machine or a session also deletes its entries and sets, through foreign keys with `ON DELETE CASCADE`; the app first saves all of them in **trash_items**.
