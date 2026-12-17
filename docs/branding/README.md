# Ember Arc branding

Ember Arc's logo depicts a living ember inside an open progress ring. The upper-right gap represents ongoing progress. The flat mark is the primary identity; the detailed gradient is for larger brand placements and the splash screen.

| Asset | Use |
| --- | --- |
| [Basic dark](svg/ember-arc-basic-dark.svg) | Primary logo and launcher icon |
| [Basic light](svg/ember-arc-basic-light.svg) | Light surfaces |
| [Detailed dark](svg/ember-arc-detailed-dark.svg) | Splash artwork and large graphics |
| [Horizontal dark](svg/ember-arc-horizontal-wide-dark.svg) / [light](svg/ember-arc-horizontal-wide-light.svg) | README and website |
| [Monochrome](svg/ember-arc-mono-white-on-black.svg) | One-ink artwork |
| [Adaptive foreground](svg/ember-arc-adaptive-foreground.svg), [background](svg/ember-arc-adaptive-background.svg), [monochrome](svg/ember-arc-adaptive-monochrome.svg) | Android adaptive icon layers |
| [Social preview](social-preview.png) | 1280 × 640 GitHub repository social image |

The remaining SVGs include stacked lockups, alternative palettes, wordmarks and launcher mask previews. Exact hex values are in [palette-manifest.json](palette-manifest.json).

The primary colours are charcoal `#201A18`, ember orange `#FF7848` and cream `#FFE5CA`. Android uses a transparent monochrome silhouette for notifications and for system-tinted icons on supported launchers. The Android vector resources are in `android/app/src/main/res/`; the Dart asset in `assets/branding/` is a PNG export of the primary SVG. The startup logo is a transparent export of the detailed mark.

Existing screenshots in [the gallery](../screenshots/README.md) predate the rebrand. They preserve the real UI captured at the time, including the previous branding.

Wordmark letter shapes are outlined from Space Grotesk, distributed under the [SIL Open Font License](Space-Grotesk-OFL.txt). The project remains licensed under [GPL-3.0](../../LICENSE).

To apply the social image, open the repository's Settings → General → Social preview and upload `social-preview.png`. Adding this file alone does not change GitHub's repository social preview setting.
