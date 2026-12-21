# Integrated experience verification

Use a test device or emulator, not the only copy of a real habit history. Export a local backup before testing an upgrade. Keep the existing Android package ID and local-first behavior.

## Automated checks

From the repository root, using the Flutter stable toolchain:

```sh
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
flutter build apk --debug
```

The PR's CI runs analysis and the widget, domain, database and export tests. Normal Dart-only PRs skip the native build; to compile on GitHub, open **Actions → CI → Run workflow**, choose this PR's branch, and run it manually. Confirm the native build steps actually ran, not just that the job is green.

## Device acceptance

| Experience | What to check |
| --- | --- |
| Habit library | Find habits by name and category; switch between active, paused, archived and ended habits. Reorder the unfiltered active list and reopen it after an app restart. |
| Daily and weekly review | Navigate dates, compare scores against actual logs, edit a reflection and drill into the correct habit/day. Verify that open weeks, flexible schedules and protected days aren't counted as failed fixed goals. |
| Journal | Search, pin, edit and delete notes; verify that notes survive a restart and a local backup/restore. A quick reflection and the full journal must display the same saved note. |
| Reminder center | Search by name/category, switch Upcoming/Manage, clear the search and filter by status. Toggle a reminder without losing its times, configure extra reminders, grant/deny Android notification permission, then confirm real delivery on a test habit. |
| Progress cards | Preview square and story layouts and all three colors. Habit names are hidden by default; dates and names should reflect the chosen sharing options. Verify the Android chooser shares only the generated image and never journal text. |
| Smart recovery | Miss a scheduled opportunity after prior activity, open recovery from Today and Progress, and log the real next opportunity. Check that dismissal doesn't hide the Progress entry point or modify a missed day. |

## Cross-cutting checks

- English, Hindi and Gujarati; both light and dark themes.
- Narrow phone, enlarged system text, TalkBack labels, and reduce-motion enabled.
- Back navigation from every screen, switching bottom navigation tabs, returning from Android settings, and app restart.
- Long habit/category names, empty states, a large habit list, a day-start offset, and completed/paused/archived habits.
- Local backup exported before the update restores without changing database identity; no network is needed.
- Existing home-screen widgets, launcher, notification icon and timer still work.
- Verify the debug APK on a test device. Do not install a debug-signed build over a production-signed app or uninstall your data-bearing app to make it install.
