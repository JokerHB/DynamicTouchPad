# DynamicTouchPad

[English](README.md) | [简体中文](README.zh-CN.md)

A small macOS menu bar app for one-finger edge gestures on MacBook and Magic Trackpad devices.

[Download the universal app and checksum](https://github.com/JokerHB/DynamicTouchPad/releases/latest) · macOS 13+ · Apple silicon and Intel

| Start a swipe | Slide up | Slide down |
| --- | --- | --- |
| Left edge | Brighten | Dim |
| Right edge | Raise volume | Lower volume |

The left and right edges are the only gesture zones. Assign **Brightness**, **Volume** or **Off** independently to each side. Corners follow their side: when that side is enabled, a vertical swipe starting in a top-left or bottom-left corner adjusts brightness, and one starting in a top-right or bottom-right corner adjusts volume. Horizontal swipes along the top or bottom edge are ignored.

## Changes in 0.5.0

Top- and bottom-edge playback gestures have been removed, including relative fast-forward and rewind, Drag timeline, and the Now Playing and QQ Music/Bilibili shortcut integrations. DynamicTouchPad no longer uses or requests Accessibility permission, and no permission is required. If you previously granted it to DynamicTouchPad, you can remove it in **System Settings → Privacy & Security → Accessibility**. Brightness and volume side gestures, Launch at login and manual update checks remain unchanged. Existing brightness/volume, edge width, sensitivity, direction, haptics, overlay, menu bar and login settings are kept; removed top/bottom and timeline preferences are no longer read.

## Install and use

1. Download the ZIP and matching SHA-256 file. In their folder, run `shasum -a 256 -c DynamicTouchPad-0.5.0-universal.zip.sha256`.
2. Unzip and drag DynamicTouchPad.app to Applications. The build is ad hoc signed and has no Apple notarization. If macOS blocks opening, review [Apple’s guidance](https://support.apple.com/en-us/102445) and only proceed if you trust the source. You can also build locally.
3. Open the app and slide one finger vertically along the left or right edge, within the outer 8% of the trackpad (default). Begin at the edge. A swipe from the center, a click-drag or a second finger cancels recognition. Normal macOS cursor movement still applies.
4. Click **Done** to keep it running. Use the menu bar to open Settings or About, pause or resume gestures, or quit. With the icon hidden, open DynamicTouchPad again from Applications or Spotlight.

Adjust edge width (4–15%, default 8%), sensitivity (0.50×–2.00×, default 1.25×) and vertical direction. Sensitivity applies to brightness and volume. Faster swipes produce more frequent haptic ticks on both side edges. Haptic ticks, the level display and the menu bar icon are independent switches. Preferences stay on the Mac.

## Launch at login

Open DynamicTouchPad from Applications and turn on **Launch at login**. This option is off by default. If macOS requires approval, click **Login Items…** and allow DynamicTouchPad. The app starts in the background when you sign in, including after a restart. It remembers paused gestures and menu bar visibility. Open it again from Applications or Spotlight to see settings. Turn off **Launch at login** to remove the login item without quitting the running app.

## About and updates

Open **About DynamicTouchPad** from the menu bar, or click **About** at the bottom of Settings, to see the app icon, installed version number and build number. Click **Check for Updates…** to ask GitHub for the latest published release. When a newer version exists, the window displays its version and a **Download…** button that opens the release page in your default browser; the app does not download or install the update itself. If the installed version is the latest, the window shows “You're up to date.” The **GitHub** and **Releases** links open in your default browser.

Update checks are manual and run only when you click the button. The app makes a `HEAD` request to the public `/releases/latest` page and follows its redirect; as with any web request, GitHub receives the request’s IP address and user agent, which includes the installed version. The request does not use your GitHub account or retain cookies. No check runs at launch or in the background, and no account is required. If GitHub cannot be reached or returns an error, the window shows the failure and you can try again.

## Hardware notes

- Haptic ticks are sent to the trackpad that detected the swipe. With haptics enabled and a Magic Trackpad connected, **Test Magic Trackpad** appears and sends a single pulse to each connected Magic Trackpad. “Pulse sent” means macOS accepted the request. If you feel nothing, check Force Click and haptic feedback in System Settings, then reconnect and try again. Original non-Force Touch trackpads lack an actuator.
- Use the reconnect (circular-arrow) button after attaching or reconnecting a Magic Trackpad or changing audio devices. The app also reconnects on wake. Haptics require compatible hardware and macOS feedback settings.
- Brightness targets the active built-in panel, falling back to the primary display with the lid closed. Hardware dimming stops at 5%. When the display cannot report brightness, **Software dimming** uses a click-through shade over the primary screen down to 25% visibility. This leaves the backlight unchanged and may appear in screen captures. Raise brightness to full (up by default, down with **Reverse vertical swipes**), pause or quit to clear it.
- Volume uses the default Core Audio output and preserves mute. Fixed-volume devices such as some HDMI outputs may show **Unavailable**.
- The app uses private MultitouchSupport and DisplayServices interfaces. macOS updates can break these interfaces. Touch data is processed in memory. The app has no analytics or gesture history; its only network access is the manual update check described above.

## Build and test

With Xcode or the macOS command line tools installed, run these commands in the repository root.

```sh
Scripts/test.sh
Scripts/build.sh
open dist
```

The tests exercise raw frame decoding, side-edge gesture cancellation and direction, top/bottom-edge exclusion and corner handling, sensitivity, level limits, speed-dependent per-device haptics, login-item behavior, settings persistence, version ordering, release-URL validation, update outcome checks, request construction and About-window state transitions. The build script compiles both architectures, signs the bundle, creates a ZIP, checks the extracted signature and writes a SHA-256 file. No third-party dependencies are needed.

For a hardware smoke test, try short vertical swipes on both side edges, then a center-to-edge swipe and two-finger scroll. Confirm that horizontal swipes along the top or bottom edge are ignored, while vertical swipes starting in a corner still adjust that side. Check pause and resume, turn off haptic feedback, and hide the icon. Reopen the app and confirm the settings persist. Open About to confirm the version number and run **Check for Updates…**.

Pushing a change to `Info.plist` on `main`, or manually running the **Package macOS app** workflow on `main`, runs the tests, builds the app and creates a `v<version>` GitHub Release with the universal ZIP and its SHA-256 file. Publishing fails if that version’s release already exists.

## Project structure

```text
Sources/
  Gesture.swift          One-finger side-edge gesture state machine, mapping and steps
  Trackpad.swift         Trackpad discovery, frame decoding and per-device haptics
  Levels.swift           DisplayServices brightness and Core Audio volume
  Dimming.swift          Software shade when hardware brightness is unavailable
  Settings.swift         Settings UI, UserDefaults persistence and on-screen HUD
  LoginItem.swift        SMAppService login item
  About.swift            About window, version display and update-check UI
  Update.swift           Version ordering and GitHub release lookup
  main.swift             Menu bar icon, windows and app lifecycle
Scripts/
  build.sh               Universal build, signing, packaging and verification
  test.sh                Compile and run tests
  Icon.swift             Generate AppIcon.icns
Tests/main.swift         Gesture, haptics, login item, settings and update tests
Info.plist               Version, bundle identifier and minimum macOS version
.github/workflows/       Automated tests, build and release
```
