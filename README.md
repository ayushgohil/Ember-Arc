<h1 align="center">Ember</h1>

<p align="center">
  A private, local-first habit and streak tracker for Android.<br>
  Tap a ring, keep the streak burning, and keep your data on your own phone.
</p>

<p align="center">
  <a href="LICENSE"><img alt="License: GPL-3.0" src="https://img.shields.io/badge/license-GPL--3.0-blue"></a>
  <a href="https://github.com/ayushgohil/Habit-Tracker-APP/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/ayushgohil/Habit-Tracker-APP?include_prereleases"></a>
  <img alt="Android 8.0+" src="https://img.shields.io/badge/Android-8.0%2B-3DDC84">
  <img alt="Built with Flutter" src="https://img.shields.io/badge/built%20with-Flutter-02569B">
  <a href="https://github.com/ayushgohil/Habit-Tracker-APP/releases"><img alt="Downloads" src="https://img.shields.io/github/downloads/ayushgohil/Habit-Tracker-APP/total"></a>
  <a href="https://github.com/ayushgohil/Habit-Tracker-APP/stargazers"><img alt="Stars" src="https://img.shields.io/github/stars/ayushgohil/Habit-Tracker-APP?style=flat"></a>
</p>

## Ember in action

<p align="center">
  <a href="docs/screenshots/ember-gallery.png"><img src="docs/screenshots/ember-gallery.png" alt="Five actual Ember Android screens: daily dashboard, weekly insights, advanced analytics, habit history and milestones"></a>
</p>

Captured from Ember running on an Android emulator with fictional habits and sample progress.

**Full-resolution screens:** [Dashboard](docs/screenshots/demo/home.png) · [Weekly insights](docs/screenshots/demo/insights.png) · [Advanced analytics](docs/screenshots/demo/analytics.png) · [Habit history](docs/screenshots/demo/history.png) · [Milestones](docs/screenshots/demo/milestones.png)

See the [screenshot capture notes](docs/screenshots/README.md) and [store listing draft](docs/STORE_LISTING.md).

## Why Ember

- **Yours alone.** No account, no ads, no app usage telemetry and no server. Your habit data is stored on your phone, and Ember's own manifest does not ask for internet access. See the [privacy policy](PRIVACY.md) for details about exports, Health Connect and device backups.
- **Built around streaks.** Rings, flexible schedules, streaks that warn you before they break, and a stats screen that shows how you are really doing.
- **Lives on your home screen.** Seven widgets, a Quick Settings tile and launcher shortcuts let you log a habit without opening the app.
- **Open and changeable.** Ember is free software under the GPL-3.0. Read it, change it, and help make it better.

## Getting started

On a fresh install, choose a language and create your first habit, restore a backup, or skip to Home. Open **Look and day → About Ember** to see the installed version, licenses, source code and privacy policy.

## Features

**Languages**

Choose English, हिन्दी (Hindi) or ગુજરાતી (Gujarati) under **Look and day → Language**. Ember follows your phone by default and falls back to English. Your saved habit names, notes, units and categories stay as you entered them.

**Tracking**
- Tap a ring to log a habit or long-press for details, editing, pausing, archiving and deleting
- Give habits a category in Basics, group their rings, or filter by category and status. The progress bar always covers the full day.
- Normal, negative ("keep under this limit") and timed habits; habits that need several taps a day, such as 8 glasses of water
- Schedules: every day, chosen weekdays, N times a week, every N days, and weekly, fortnightly, monthly or yearly goals
- Log past days, add a note for each day, undo, and set the hour your day starts
- Reminders for every habit at the times you choose
- Habit templates, a habit library for pausing, restoring and reordering, and an Up Next list

**Smart reminders and snooze**

- In a habit's Schedule, turn on Daily reminder and optionally Smart reminders. Ember learns from the first check-in on each day. After three consistent days it can remind you 15 minutes before your usual time. Your chosen time stays available as a fallback.
- Smart reminders can show how much is left. Extra reminder times and second nudges stay fixed.
- Snooze a notification for 10 or 30 minutes without opening Ember. A snooze stays within your habit day. Android may delay delivery.

**Milestones**
- Tap the trophy on Home for six badges earned from your habit history.
- Start a 3, 7, 14 or 30-day challenge. Successful days can be separate.
- Freeze an unfinished day for one habit or plan a vacation for all habits. Protected dates silence habit reminders. Real logs still count and you can return early.

**Timers**
- A full-screen timer with a progress ring that keeps running with the app closed
- Split a goal into sessions (for example four 25-minute focus rounds), with a notification when each one ends
- A session that crosses midnight is credited to each day it ran on

**Streaks and stats**
- Open Insights beside the Home date or from a habit’s stats to explore 12 weeks of activity. Tap a day for amounts and targets, or compare the latest seven days with the previous seven.
- Switch between all habits, a category and a single habit. Insights run on your phone.
- Open **Insights → Analytics** for 7, 30, 90, 365-day or custom ranges (up to 3,660 days), consistency scores, trends against the previous range, strongest weekdays, monthly summaries, and local suggestions. Scores use whole, closed schedule periods, including flexible quotas; today and incomplete boundary periods are excluded.
- Current and best streak, completion rate and total done for every habit and schedule
- A warning when today's streak is about to be lost
- A calendar you can tap to fix any day, and week, month and year charts you can touch for details

**Widgets and shortcuts**
- A today's-list widget, plus six card widgets (streak, ring, week, trend, month and grid) in Dark, Glass and Colour styles
- A Quick Settings tile that logs your next habit, and launcher shortcuts
- Broadcast actions for Tasker and similar automation apps

**Look and feel**
- 32 colour themes, light, dark and follow-the-phone modes, and almost 300 habit icons

**Your data**
- Optional Health Connect: read steps, workouts and sleep to complete habits, and write water you log
- Back up to a file and restore it, import from CSV
- Optional app lock using your fingerprint, face or screen lock

## Download

Get the latest APK from the [Releases page](https://github.com/ayushgohil/Habit-Tracker-APP/releases/latest).

| Your phone | File to pick |
| --- | --- |
| Almost every phone from the last several years | `ember-…-arm64-v8a.apk` |
| Older 32-bit phones | `ember-…-armeabi-v7a.apk` |
| Emulators and some Chromebooks | `ember-…-x86_64.apk` |

Every release is signed with the same key, so a new APK installs over the old one and keeps your habits. `SHA256SUMS.txt` on each release lets you check your download.

**Obtainium (automatic updates).** Add `https://github.com/ayushgohil/Habit-Tracker-APP` in [Obtainium](https://github.com/ImranR98/Obtainium) and set the APK filter to `arm64`.

F-Droid and IzzyOnDroid listings are planned.

## Privacy

Ember stores habits, notes and settings in a local SQLite database. Ember has no service that uploads your habit data. Exports, device backups and optional Health Connect writes have their own controls. Read the [privacy policy](PRIVACY.md). Optional features ask for their own permissions: notifications and exact alarms for reminders, and Health Connect access if you turn on health syncing. You can remove any of them in Android settings.

## Build it yourself

You need the [Flutter SDK](https://docs.flutter.dev/get-started/install) (3.27 or newer), JDK 17 and the Android SDK (Android Studio installs both).

```bash
git clone https://github.com/ayushgohil/Habit-Tracker-APP.git
cd Habit-Tracker-APP

flutter pub get
dart run build_runner build --delete-conflicting-outputs   # database code
flutter run                                                # on a phone or emulator
```

Run `flutter analyze` and `flutter test` before you open a pull request. A local build is signed with Android's debug key, which is fine for trying things out. Release signing is explained in [docs/RELEASING.md](docs/RELEASING.md).

## Contributing

Bug reports, ideas and pull requests are welcome, whether it is a typo, a new icon, a translation fix or a whole feature.

1. Read [CONTRIBUTING.md](CONTRIBUTING.md) for setup, checks and what a good pull request looks like.
2. Skim [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) to find your way around the code.
3. Look for issues labelled `good first issue`, or open one to talk through your idea first.

Please follow the [Code of Conduct](CODE_OF_CONDUCT.md). To report a security problem privately, see [SECURITY.md](SECURITY.md).

## Roadmap

- Capture release screenshots and complete store submission
- Optional backup to your own Google Drive
- More languages
- A Wear OS companion

Not planned: Screen Time tracking (Android only allows it with a special usage-access permission), accounts and cloud sync.

## License

Ember is free software, released under the [GNU General Public License v3.0](LICENSE). You can use, study, change and share it, and any version you share must stay open under the same license.

Copyright (C) 2026 Ayush Gohil.
