# Whitescreen

A small native Mac app that turns your screen into a white light source, inspired by [whitescreen.online](https://whitescreen.online). A temperature slider moves from cool white through neutral white to a warm nightlight, while a separate brightness slider controls the light level.

Whitescreen fills the display using an ordinary window on your current desktop. It never enters macOS full screen or creates a separate Space. Restore the window whenever you want to keep it alongside other apps.

![Whitescreen with the neutral white preset](docs/neutral.png)

## Use

- Drag the temperature slider or choose **Cool**, **Neutral**, or **Nightlight**.
- Drag the brightness slider independently from **0%** (black) to **100%** (the selected tint at full brightness).
- Press **F** or **⌘ Return** to switch between a screen-filling and regular window.
- Press **Esc** to restore the regular window.
- Press **H** to hide or show both sliders and the other controls; click anywhere to bring hidden controls back.
- Press **← / →** to adjust the temperature; **1 / 2 / 3** select the presets.
- Press **↑ / ↓** to adjust brightness in 1% steps, or hold **Shift** for 5% steps.
- Press **⌘ Q** to quit.

Your last temperature and brightness are remembered between launches. The app works entirely offline.

The temperature range runs from 9000 K to 1800 K, with neutral white at 6500 K. These are visual approximations, not calibrated light measurements. Display settings, True Tone, and Night Shift affect the result. The brightness slider dims the app's light without changing your display's hardware brightness or system color settings.

## Download

Download the universal Mac ZIP from [Releases](https://github.com/mihatm8/whitescreen/releases/latest), extract it, and move **Whitescreen.app** to Applications. Requires macOS 13 or newer and supports Apple silicon and Intel Macs.

The app runs natively on both Apple silicon and Intel Macs, without Rosetta. Packaging verifies both architectures and requires native execution when macOS opens the app.

Release builds are ad-hoc signed and are not Apple-notarized. macOS may require you to allow the first launch in **System Settings → Privacy & Security → Open Anyway**.

## Build

Install Xcode or the Xcode Command Line Tools with Swift 6 or later, then run:

```sh
./scripts/test.sh
./scripts/build-app.sh
open dist/Whitescreen.app
```

The script builds the app, generates its icon, signs the bundle locally, and creates a ZIP and SHA-256 checksum in `dist/`. Build both processor architectures with:

```sh
./scripts/build-app.sh universal
```

Open `Package.swift` in Xcode to work on the app. The project uses AppKit and Swift Package Manager, with no external dependencies.

## Releases

The GitHub Actions workflow tests and builds every push to `main`. Pushing a version tag such as `v1.0.0` also publishes the universal app ZIP and checksum to GitHub Releases. `APP_VERSION` and `APP_BUILD` can be set when building locally.
