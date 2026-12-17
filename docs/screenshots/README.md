# Ember Arc screenshots

The [README gallery](ember-gallery.png) assembles original screenshots from an Android emulator running the app under its previous name at commit `d3a88889`. Each panel is a real app view, resized proportionally for the collage, with the transient log notification and Android navigation bar trimmed from the bottom; the [individual PNGs](demo/) retain their captured resolution.

The emulator uses an isolated local database populated with six fictional habits (Morning walk, Drink water, Meditate, Read, Focus session, and Journal) and 12 weeks of illustrative progress. The capture also logs Morning walk through the app UI and verifies the saved completion. The focus timer did not pass the capture script’s UI check, so it is not featured in this gallery. No personal information or production data is used.

## README artwork

The [archived hero banner](promo/ember-banner.png) and five feature cards in [promo/](promo/) were composed before the Ember Arc rebrand. The phone content comes from the unchanged original PNGs above, proportionally resized, with the same bottom snackbar/navigation crop and rounded presentation corners. The README now uses the new [Ember Arc logo system](../branding/README.md). The archived banner and original screenshots preserve the previous branding; the cards do not represent a newer capture or a different app UI.

Keep the existing `demo/` PNGs and `ember-gallery.png` when updating the promotional artwork. Only advertise released functionality in store listings; this README gallery previews the development build.

## Capturing store screenshots

Use a clean emulator or test device with the release candidate installed, no personal data, and notifications hidden. A 1080 × 2400 portrait emulator is a useful starting point. Capture real UI at native resolution. Review the current store asset requirements before uploading.

Create fictional habits such as Read, Morning walk, Focus session and Drink water. Use only invented log history and categories. Capture screens in each listing language where practical.

| Filename | What to show |
| --- | --- |
| welcome.png | Fresh welcome screen and language choices |
| home.png | A few partially completed and completed habits |
| create.png | Habit setup with a clear goal and schedule |
| insights.png | Activity heatmap and weekly comparison with sample history |
| milestones.png | Earned badges and an active challenge |
| timer.png | A sample running focus timer |
| widgets.png | Home-screen widgets with the test habits |
| themes.png | Appearance settings and language selection |

Once the required screen is visible, from the repository root with Android platform tools available:

```bash
bash tool/capture_store_screenshot.sh en home
bash tool/capture_store_screenshot.sh hi welcome
bash tool/capture_store_screenshot.sh gu welcome
```

The helper saves a PNG under this directory in the selected language folder. It never clears app data or changes the phone's settings. Set `ANDROID_SERIAL` or use one connected device. Check every captured image for private information, clipping, missing glyphs and system dialogs before committing or publishing it. Keep uncropped screenshots as the source assets.
