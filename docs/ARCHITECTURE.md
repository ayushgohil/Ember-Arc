# How Ember Arc is put together

A tour of the code for anyone who wants to change it. Ember Arc is a Flutter app (Android only for now) with a local SQLite database and no server.

## The big picture

```
 Drift database (SQLite)         lib/data/database.dart
        │  streams
        ▼
 Riverpod providers              lib/data/providers.dart
        │  HabitView, HabitHistory, HabitActions
        ▼
 Screens and widgets             lib/ui/…

 Pure logic (no Flutter)         lib/core/…   ← streaks, schedules, goals, timers, dates
 Side effects                    lib/notifications, lib/health, lib/widgets, lib/security
 Android side                    android/app/src/main/kotlin/…
```

Data flows one way. The database emits streams, providers combine them into ready-to-draw views, screens read the providers, and every change goes back through `HabitActions` into the database.

## Folders

| Folder | What lives there |
| --- | --- |
| `lib/core/` | Pure Dart with no Flutter imports, so it is easy to test: `day.dart` (day boundaries), `streak.dart` (streak engine), `goals.dart` (goal history), `timer.dart` (timer state and sessions), `history.dart`, `habit_templates.dart`, `habit_icons.dart`, `link.dart` |
| `lib/data/` | `database.dart` (tables, migrations), `providers.dart` (Riverpod providers and `HabitActions`), `backup.dart`, `csv_import.dart`, `day_start.dart` |
| `lib/theme/` | `ember_theme.dart` (palettes, `EmberColors`) and `theme_controller.dart` (light, dark, follow the phone) |
| `lib/ui/` | One folder per screen: `home`, `add_habit`, `stats`, `timer`, `library`, `notes`, `backup`, `privacy`, `appearance`, plus shared bits in `common` |
| `lib/notifications/` | Reminders and timer notifications |
| `lib/health/` | Health Connect reading (`health_sync.dart`) and writing water (`health_writer.dart`) |
| `lib/widgets/` | Home-screen widgets, launcher shortcuts and widget actions |
| `lib/security/` | The app lock |
| `android/` | The Android project: Kotlin widget providers, resources and the manifest |
| `test/` | Unit and widget tests |
| `tool/` | Maintainer scripts, such as the widget preview generator |

## Database

Drift tables, all in `lib/data/database.dart`:

- `Habits`: name, optional category, icon key, colour, task type, schedule, goal, reminders, timer session length, limit mode, link and more
- `Completions`: one row per habit per day, holding an amount (taps, or seconds for timed habits)
- `DayNotes`: the journal note for a day
- `ActiveTimers`: a running or paused timer, stored as banked seconds plus a start time so it survives the app closing
- `HabitGoals`: the goal history, so changing a goal does not rewrite the past

The generated `*.g.dart` files are not committed. Run `dart run build_runner build --delete-conflicting-outputs` after changing a table.

**Changing the schema:** raise `schemaVersion`, add a step to the migration that keeps existing data (usually `m.addColumn`), and test it. Old backups must still restore (see `lib/data/backup.dart`).

## Milestones and time off

Schema 15 adds `DayProtections` and `HabitChallenges`. A freeze has one date and a habit ID. A vacation has no habit ID and includes both endpoints. Returning early preserves past dates. The reminder planner checks these dates both in the foreground and in the periodic Android job. Timers are independent.

A completed period still counts. When protected dates cover the shortfall for an unfinished period, it contributes neither a win nor a miss to streaks or the completion denominator. A protected day with no time logged never generates a limit-mode win.

Badges and challenge progress are computed from local history. A challenge counts distinct days meeting the goal from its start until the next attempt. Editing past logs can change earned badges and challenge results. Deleting a habit removes its challenges and freezes. JSON backup version 2 includes both tables and still accepts version 1 on restore.

## Dashboard

Schema 14 adds a category label to each habit. Older rows and JSON backups default to an empty label. The dashboard groups labels without regard to case or extra spaces, using the first spelling in saved order. Unassigned habits appear last when grouping is enabled.

`lib/ui/home/dashboard.dart` derives the visible habits from the selected day. The status counts reflect the selected category. Off days are separate from scheduled habits. The daily progress bar and completion celebration use every due habit on that date. Changing dates resets the filters. Only the grouping and Up Next display preferences persist between launches.

`HomeDayOverview` displays saved due counts and percentage independently of filters, with a shared progress tween keyed by date and reduced-motion state. A day without due habits has an explicit no-goals state instead of a misleading completion percentage. Home cards keep the existing keyed completion ring and both accessible actions; they add localized saved-status labels and a display-only contrast adjustment for habit colors on the active surface. Grid columns adapt to available width and text scale, and the header and category controls stack at compact widths. No new settings or persisted data are needed.

### Accessibility and dashboard performance

The progress grid uses lazy sliver rows rather than an eager wrap. Visible and nearby cards retain their saved-state keys, natural text height, and original motion and navigation behavior. At larger font sizes, habit names, statuses and streaks can wrap without a line limit. Ring, warning and text colors are adjusted against the actual card surface without changing saved habit colors.

Habit cards expose the current log action, streak risk, and a named details action to screen readers. Keyboard users can tab to a card, press Enter or Space to log, and press Shift+F10 for details. A visible focus outline is independent of motion. The Up Next toggle announces its state, and the reorder handle has a 48 dp touch target.

Completion and goal history are indexed once per stream emission and shared by Home (including past dates), the real-today widget feed, and individual history. Completion maps are read-only snapshots. Reminder data grouping skips disabled habits while the scheduler still receives the full habit list to cancel disabled reminders. No schema, preference, backup or notification identifiers change.

To check on a phone, scroll a dashboard with many habits, log and undo in a lower row, and revisit a date. Try TalkBack actions, an external keyboard, maximum system text size, light and dark palettes, and reduced motion. For numerical performance measurements, use a profile build on a physical device and compare frame timings for the same dataset; widget tests cover lazy construction and history reuse rather than claiming frame-rate or battery savings.

### Primary navigation

`MainNavigationShell` replaces the post-welcome Home route with four primary destinations: Today, Habits, Progress and Settings. The root Scaffold owns the navigation bar and add-habit action (available on Today and Habits), so feedback and the action sit above the bar. The selected destination is session-local: new launches start on Today. Each tab is created only on its first visit and retains its widget state, independent primary scroll controller and page storage. Inactive tabs have disabled tickers, focus and Hero flights; only the selected tab is onstage. The incoming content fade and navigation animation respect Reduce motion.

Habit management reuses the library and editor, and Progress reuses the overview/analytics tabs with the trophy shortcut to milestones. Progress tracks the real current day; Today's contextual Insights shortcut still opens a separate report for the selected date and category. Settings links to the existing appearance, backup, privacy/automation and about flows. Secondary routes, modal sheets, launcher shortcut timers, onboarding and the app lock continue to use the root navigator. Android Back pops a secondary route first, returns from a primary tab to Today, and from Today allows the platform to leave the app. No data or preferences are migrated.

## Visual design system

`lib/theme/ember_design.dart` defines a shared 4/8/12/16/20/24/32 logical-pixel spacing scale, 12/16/20/28 dp control, field, card and sheet corners, and the platform-font text hierarchy. `emberTheme` applies these to Material buttons, cards, inputs, app bars, sheets, dialogs, list tiles and feedback. Surfaces use low elevation and a subtle edge rather than stacked shadows; the FAB retains modest elevation.

All palette IDs, raw accent colors, selected habit colors and stored preferences remain intact. `EmberColorRoles` derives readable text, muted text, accent foregrounds and foregrounds on filled controls from the current palette. It blends a foreground toward black or white only where needed to reach a 4.5:1 text-contrast target across the palette's background and main surfaces. Focus and enabled field outlines target 3:1; decorative card edges do not communicate state. Use `EmberColors.accentText` for accent text/icons on surfaces, `EmberColors.ember` for brand fills and progress artwork, and `EmberColors.onEmber` on a raw accent fill.

Use `EmberSurface` for panels and rows that need a shared Material surface; choose raised only for secondary emphasis, and clip interactive rows when needed for ink effects. Animated/illustrated cards keep their existing renderers but use the same corner and spacing tokens. `EmberEmptyState` provides a content-sized layout with localized caller-owned text and optional action/illustration. The caller owns scrolling and data state. Keep custom chart geometry, habit identity colors and motion behavior independent; do not introduce fixed text heights or replace localized labels with decorative copy.

## Motion and interaction

Use `EmberMotion` in `lib/ui/common/ember_motion.dart` for app-controlled animation durations and curves rather than per-widget constants. Press feedback is 110 ms, quick transitions 160 ms, standard transitions 220 ms, emphasis 320 ms and progress 420 ms. The existing habit-created celebration retains its one-shot timeline. For habit rings, start at the stored progress and animate only subsequent changes; Flutter's implicit animations can retarget from the currently displayed value.

`EmberInteractionScope` sits above the navigator and merges the user's Reduce motion choice with Android's accessibility preference. App-controlled decorative transitions use zero duration for reduced motion, and bottom sheets use the no-animation style. Functional progress indicators retain their framework behavior. `EmberPressable` provides visual press feedback without changing the outer gesture target or replacing existing accessibility actions. Use `EmberHaptics` for explicit app haptics so they honor the user’s preference independently of motion.

`lib/theme/interaction_controller.dart` stores both choices in SharedPreferences and loads them at startup. These are device-local UI preferences, not habit data, and do not change the backup schema.

### Page and shared-element transitions

`emberPageTransitionsTheme` in `lib/ui/common/ember_navigation.dart` keeps Material routes and Android's native predictive-back transition builder. App page and bottom-sheet entrances use 320 ms; exits use 220 ms. Reduced motion uses zero-duration Android page routes and sheets, bypasses decorative page transitions, and disables shared-element flights. Navigator state, back guards, dialogs and deep links retain their existing behavior.

`HabitSharedIcon` shares only the stable habit glyph. A tag contains its habit ID, viewed day and source (grid, Up Next, ended library or timer banner), so the same habit may appear more than once without competing Hero tags. Destination headers can use the selected habit snapshot during loading; live providers still supply the actual data. Completed grid cards use normal routes instead of flying a hidden glyph. Menu-to-page navigation waits for the sheet's overlay to finish dismissing, avoiding overlapping animations.

### Habit completion feedback

The ring progress tween remains independent of a 640 ms one-shot completion timeline. `HabitCheckPainter` draws a rounded check and `HabitCompletionHaloPainter` paints a bounded translucent ring; both repaint directly from the controller and stop at rest. The inner symbol crossfades, and undo cancels the pulse while the ring retargets from its current value. A grid tile is keyed by habit, viewed day, target and goal mode, so restored progress and changes to dates or goals do not replay a completion. Limit-based habits show their saved status but do not celebrate crossing back under a limit. Reduced motion shows the final check without the pulse.

Home's explicit successful logging actions select one haptic: selection for partial progress or corrections, confirmation for a newly completed positive goal, and celebration in place of confirmation for the last due goal. Passive updates and browsing dates no longer cause a daily vibration. All haptics respect the local preference.

### Daily completion reward

The whole-day completion card remains a projection of saved due habits, independent of dashboard filters. Only a successful explicit positive-goal log that finishes the real, currently viewed day requests the visual celebration; it shares the existing last-due haptic decision. The session-local `dailyCelebrationDayProvider` remembers the last rewarded day, so undo/re-completion, category changes and returning from history do not replay it. No preference or database writes are added. Saved completions, rest days, background updates and historical edits render without a burst.

`DailyCompletionBanner` is keyed by day and starts its 960 ms timeline only on a request edge. The timeline can handle the saved-state stream arriving before or after the request; it does not queue another replay. Undo, hidden routes and reduced motion stop the effect. A bounded painter repaints the small logo area only, while the localized static completion summary stays available. The existing Home logging snackbar keeps Undo and adds a short completion confirmation for the first reward, even when the banner is scrolled out of view.

## Insights

Home opens Insights through the selected Ember Arc day and carries over the category. The status filter stays on Home. An individual report opened from Stats ends on the earlier of the habit's end date and the current Ember Arc day.

`lib/data/insights.dart` uses the existing habit, goal and completion streams. It includes habits active during the displayed window, excluding currently paused and archived habits. The database does not record past pause intervals. The newest week ends on the selected day and the heatmap starts eleven Mondays before the current week's Monday.

`lib/core/insights.dart` uses the target and schedule in force on each date. Each habit can meet its goal once per day. The two seven-day windows compare counts of goals met, partial goals and days with progress. The heatmap sums progress capped at one per habit, scaled against the largest daily total or one, whichever is greater. An outlined cell has no eligible goals. A filled neutral cell has goals with zero progress.

A flexible schedule contributes on logged days without imposing a daily quota. Limit habits count days within the limit, including zero. The streak engine still evaluates whole periods. Insights never writes logs or changes streaks.

### Advanced analytics

The Analytics tab shares the habit/category selection with the weekly overview but has its own date range. `lib/data/analytics.dart` indexes all saved habits, completion rows, goal histories and protections using existing provider streams. It includes ended habits through their end date and paused or archived habits before their current stop date. Historical pause intervals are not recorded.

`lib/core/analytics.dart` reuses the calendar period boundaries from the streak engine. A consistency score is completed periods divided by eligible periods, giving one vote per closed daily, weekday, interval, weekly, fortnightly, monthly or yearly period. Partial progress and misses appear separately. Whole periods must be inside the selected range and active dates. Today is excluded until it closes. Amount changes use the daily historical target; incompatible schedule changes break the period and omit it. Real successes take priority over protected dates, and protected dates can excuse a shortfall. Unscored ranges show a dash rather than zero.

Trends compare the preceding range of equal calendar length using habits with scores in both windows. Weekday analysis uses only daily/fixed-weekday periods and requires repeated observations for strongest days. Monthly summaries group by period end month. Suggestions are rule-based over sufficient local history; no data leaves the device. The weekly activity heatmap retains its own activity-based semantics.

## Days, schedules and streaks

- People can choose when their day starts (for example 4 am). Always go through `lib/core/day.dart` (`currentDay`, `currentDayKey`, `dayKey`, `addDays`) rather than comparing raw `DateTime.now()` values.
- A day is stored as a `yyyy-MM-dd` key.
- `lib/core/streak.dart` turns a schedule and the completion history into current and best streaks, completion rate and the "streak at risk" warning.
- "Limit" habits (keep under a time) count every day under the limit as done.

## Timers

`TimerState` in `lib/core/timer.dart` stores banked seconds and when it last started running, so the elapsed time is always recomputed from the clock. `SessionPlan` splits a goal into sessions, and `timerShares` divides a timer that crosses a day change between the days it ran on. Notifications for session ends and the goal are scheduled in `habit_notification_service.dart`.

## Smart reminders and snooze

Schema 16 adds `Habits.smartReminders` (off by default) and a nullable `Completions.checkInMinute`. Old backups restore with manual timing. JSON exports include the setting and recorded minutes. With smart timing on, the first live log for a habit day saves its local minute. Later taps preserve it. Clearing the log removes it. CSV imports, backdated entries and Health Connect sync supply no samples.

For each scheduled day, Ember Arc looks at the preceding 28 days. It measures minutes from the user's day start. At least three samples must fall within an hour of the median. The main alert moves to 15 minutes before that median, bounded by the day start. Otherwise Ember Arc uses the saved manual time. Extra times and nudges stay fixed. Coincident slots produce one notification.

The reminder payload includes the habit ID and habit day. Done and snooze recheck the date, current habit, schedule, time off and progress in a database transaction. A 10- or 30-minute snooze uses offset 999 in the habit’s notification ID block. Another snooze replaces it. A foreground refresh preserves it only while the same habit day remains eligible. Snoozes never carry past the next day start. The separate timer actions keep their existing IDs and behavior.

## Reminder renewal

Ember Arc schedules ten days of dated reminders in the foreground. When a habit has reminders enabled, Android job 2101 renews the window about once a day. It persists across reboot. The headless Dart entry point in `lib/main.dart` reads active habits and fills missing future slots without replacing today's notifications or timer alerts. Android can defer the job. Opening Ember Arc still rebuilds the schedule.

To check on a device, enable a daily reminder, close the activity and run `adb shell cmd jobscheduler run -f com.nextlyr.ember 2101` on the following day. Check that the last scheduled day advances and repeated runs do not duplicate notifications. Disable all reminders and check that the job disappears from `adb shell dumpsys jobscheduler`.

## Home-screen widgets

The six card widgets use pre-rendered images; the Today list is a native RemoteViews layout:

1. `card_data.dart` builds the numbers for each habit and card kind.
2. `card_painter.dart` draws consistent 400×400 PNGs with readable accents, date-specific values and gaps for inactive history.
3. `widget_cards.dart` caches each habit's dark, light and white-ink PNGs, replaces changed files atomically, and tells Android to refresh the widgets.
4. The Kotlin providers in `android/app/src/main/kotlin/com/nextlyr/ember/` (`EmberCardWidgets.kt`, `EmberWidgetProvider.kt`) choose the card style, expose descriptions to accessibility services, and size the Today list based on launcher options and font scale. Existing receiver classes and preference keys remain stable.
5. Taps come back into Dart through `widget_actions.dart`.

The widget picker previews are generated by `tool/make_widget_previews.py` (`python3 tool/make_widget_previews.py`, needs Pillow).

## Automation and shortcuts

`EmberAutomation.kt` receives broadcasts named `com.nextlyr.ember.action.LOG`, `COMPLETE`, `START` and `STOP` (with a `habit` text extra) and the Quick Settings tile. They end up in `widget_actions.dart` as well, so a habit changes the same way wherever the tap came from.

## Welcome and about

Startup loads the existing welcome preference alongside language and app lock. The initial route checks for saved habits (including archived ones) and notes before showing welcome. Existing installations retain the same gate and preference key; create, restore and skip dismiss it for later launches. Welcome and appearance share the language picker.

The welcome flow has three localized, scrollable pages: brand/language/privacy, practice check-in, and starter habits. Back returns to the previous page; skip, restore and a custom creation path do not require completing the practice. The demo's toggle lives only in the welcome widget, uses the same ring painter and motion policy as Home, and cannot write to Drift or schedule any reminder. Starter selections resolve through the existing manual habit template catalog and pass an editable initial draft to the normal creation wizard. Selecting a starter never saves a habit or requests permissions. Only the existing explicit Create habit action saves it. The creation celebration keeps its existing timeline and scrolls if content is larger than the viewport.

The About screen reads the installed version through the Android app-info method channel. The Health Connect rationale launches a dedicated activity and Flutter entry point that render the public privacy policy without initializing the habit database.

## Language

`lib/l10n/language.dart` loads the optional `app_language` preference before startup and in background engines. The absence of an override selects the phone language, with English as the fallback. Each isolate uses the same choice for the strings in `lib/l10n/strings.dart` and for date formatting. The root widget observes language changes and refreshes open screens, reminders, timer notifications, widgets and shortcuts. No database migration is needed.

Android uses the phone language for the launcher’s widget names and descriptions. Widget setup and the Quick Settings tile read the language saved with the last widget refresh.

## Theme and icons

`EmberPalette` describes one colour theme; `emberPalettes` lists them and `activePaletteProvider` picks the current one. Icons are stored as string keys (`habit_icons.dart`). Never rename a key: it is saved in the database and in backups.

## Where do I change…?

| I want to… | Start in |
| --- | --- |
| Change how a streak is counted | `lib/core/streak.dart` and `test/streak_test.dart` |
| Add a habit icon | `lib/core/habit_icons.dart` (add a new key; do not rename) |
| Add a colour theme | `lib/theme/ember_theme.dart` |
| Add a field to a habit | `lib/data/database.dart` (table, migration), `providers.dart`, `add_habit_screen.dart`, `backup.dart` |
| Change a chart | `lib/ui/stats/` |
| Change a widget | `lib/widgets/` and the Kotlin files in `android/` |
| Add a habit template | `lib/core/habit_templates.dart` |
| Change reminders | `lib/notifications/habit_notification_service.dart` |

## Tests

`flutter test` runs everything in `test/`. Widget tests drive the real app against an in-memory database; look at `test/home_flow_test.dart` for the pattern and its `settle` helper. See [CONTRIBUTING.md](../CONTRIBUTING.md) for the habits that keep them reliable.
