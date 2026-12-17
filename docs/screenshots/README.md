# Capturing store screenshots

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
