# Ember Arc screenshots

The [project README](../../README.md) shows the Android interface from [Ember Arc v0.3.0](https://github.com/ayushgohil/Ember-Arc/releases/tag/v0.3.0). Its banner puts Today between two tilted phones. Each of the six expandable sections features a different screen in front of two related views tilted outward.

## How the gallery was made

The capture driver ran the Flutter app on a fresh Android 15 Pixel emulator at 1080 × 2400. It filled a local database with twelve weeks of fictional activity for Morning walk, Drink water, Meditate, Read, Deep work and Journal. It used the app's own screens and settings. The entries and check-ins are examples. No personal habit data was used.

The device frames, shadows and background are presentation artwork. The screens come from Android's screenshot output. Each screen keeps its original aspect ratio, with rounded corners where it meets the frame. The banner uses the [Ember Arc horizontal logo](../branding/svg/ember-arc-horizontal-wide-dark.svg).

## Updating the gallery

Use a clean emulator or a separate test installation. Hide unrelated notifications, check for personal data and let transitions and temporary messages finish before capturing. Keep the featured phone upright and fully visible. Place two smaller phones behind it, tilted outward by 12 degrees. Use three distinct screens in each image and a different featured screen for each section.

Keep the original demo PNGs and archived collage when updating the promotional artwork. Put new README images in a directory named for the release.

## Capturing store screenshots

For store screenshots, capture unframed PNGs at native resolution. Check the current store requirements before uploading and repeat the capture in each supported language where practical.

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

Once the required screen is visible, run the matching command from the repository root with Android platform tools available.

```bash
bash tool/capture_store_screenshot.sh en home
bash tool/capture_store_screenshot.sh hi welcome
bash tool/capture_store_screenshot.sh gu welcome
```

The helper saves a PNG under this directory in the selected language folder. It never clears app data or changes the phone's settings. Set `ANDROID_SERIAL` or use one connected device. Check every captured image for private information, clipping, missing glyphs and system dialogs before committing or publishing it. Keep uncropped screenshots as the source assets.
