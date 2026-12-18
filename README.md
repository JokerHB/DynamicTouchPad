# DynamicTouchPad

[English](README.md) | [简体中文](README.zh-CN.md)

A small macOS menu bar app for one-finger edge gestures on MacBook and Magic Trackpad devices.

[Download the universal app and checksum](https://github.com/JokerHB/DynamicTouchPad/releases/latest) · macOS 13+ · Apple silicon and Intel

| Start a swipe | Slide up | Slide down |
| --- | --- | --- |
| Left edge | Brighten | Dim |
| Right edge | Raise volume | Lower volume |

## Seek playback

Slide one finger along the **top or bottom edge**. Both edges are on by default. Turn either off under **Seek playback**. At corners, the initial swipe direction selects the control.

For players that expose a seekable macOS Now Playing timeline, **Drag timeline** is on by default and turns the top or bottom edge into a progress bar. The horizontal position of your finger maps across the full width of the trackpad: the left end is the start and the right end is the end. Slide right to move forward or left to rewind; the overlay previews the requested time and total duration while the player follows. Direct dragging requires active playback and a known position and duration from the system timeline. Turn **Drag timeline** off for relative swipe seeking, where **Sensitivity** controls how far a swipe moves. Neither **Sensitivity** nor **Edge width** changes the direct 0–100% mapping; **Edge width** only sets the edge band used to start and hold the gesture.

**QQ Music and Bilibili setup** — Move the app to Applications, open its settings and click **Accessibility…**. If you trust the app, enable DynamicTouchPad in **System Settings → Privacy & Security → Accessibility**. This is a broad macOS permission for controlling apps. It is optional for brightness, volume and the system timeline. After changing permissions or replacing an ad hoc build, you may need to reopen the app and grant access again.

| Player | How to use it |
| --- | --- |
| QQ Music for Mac | Keep QQ Music in front. Swipes send its default ⇧⌘← or ⇧⌘→ shortcut. |
| Bilibili in Edge, Chrome or Safari | Keep a video or episode page in front. Click the player first if the search bar or comment box has focus. Swipes send ← or →. The page must expose its URL through Accessibility. |
| Other players | The system Now Playing interface must report active playback, elapsed time and duration, and the player must accept system seek commands. |

A short swipe sends one shortcut. Slide farther to repeat at a limited rate. The two tested players normally skip about five seconds at a time. The overlay shows the command sent. The player controls the actual step and whether it accepts a seek when paused. No shortcuts are sent to other sites, background apps or text fields. For system timeline seeks, the overlay shows the requested time and duration whether **Drag timeline** is on or off. At default sensitivity with **Drag timeline** off, a 10% swipe requests six seconds. QQ Music and Bilibili use the shortcut path (Accessibility and a foreground player are required), so they keep using the step shortcuts even when **Drag timeline** is on.

## Install and use

1. Download the ZIP and matching SHA-256 file. In their folder, run `shasum -a 256 -c DynamicTouchPad-0.4.0-universal.zip.sha256`.
2. Unzip and drag DynamicTouchPad.app to Applications. The build is ad hoc signed and has no Apple notarization. If macOS blocks opening, review [Apple’s guidance](https://support.apple.com/en-us/102445) and only proceed if you trust the source. You can also build locally.
3. Open the app and slide one finger along an edge within the outer 8% of the trackpad (default). Begin at the edge. A swipe from the center, a click-drag or a second finger cancels recognition. Normal macOS cursor movement still applies.
4. Click **Done** to keep it running. Use the menu bar to open Settings or About, pause or resume gestures, or quit. With the icon hidden, open DynamicTouchPad again from Applications or Spotlight.

Assign brightness, volume or Off independently to each side. Adjust edge width (4–15%, default 8%), sensitivity (0.50×–2.00×, default 1.25×) and vertical direction. Sensitivity applies to brightness, volume, relative swipe seeking and shortcut stepping. Drag timeline is on by default; turn it off under **Seek playback** to use relative timeline seeking. Faster swipes produce more frequent haptic ticks on all four edges. Haptic ticks, the level display and the menu bar icon are independent switches. Preferences stay on the Mac.

## Launch at login

Open DynamicTouchPad from Applications and turn on **Launch at login**. This option is off by default. If macOS requires approval, click **Login Items…** and allow DynamicTouchPad. The app starts in the background when you sign in, including after a restart. It remembers paused gestures and menu bar visibility. Open it again from Applications or Spotlight to see settings. Turn off **Launch at login** to remove the login item without quitting the running app.

## About and updates

Open **About DynamicTouchPad** from the menu bar, or click **About** at the bottom of Settings, to see the app icon, installed version number and build number. Click **Check for Updates…** to ask GitHub for the latest published release. When a newer version exists, the window displays its version and a **Download…** button that opens the release page in your default browser; the app does not download or install the update itself. If the installed version is the latest, the window shows “You're up to date.” The **GitHub** and **Releases** links open in your default browser.

Update checks are manual and run only when you click the button. The app makes a `HEAD` request to the public `/releases/latest` page and follows its redirect; as with any web request, GitHub receives the request’s IP address and user agent, which includes the installed version. The request does not use your GitHub account or retain cookies. No check runs at launch or in the background, and no account is required. If GitHub cannot be reached or returns an error, the window shows the failure and you can try again.

## Hardware notes

- Haptic ticks are sent to the trackpad that detected the swipe. With haptics enabled, **Test Magic Trackpad** sends a single pulse to each connected Magic Trackpad. “Pulse sent” means macOS accepted the request. If you feel nothing, check Force Click and haptic feedback in System Settings, then reconnect and refresh. Original non-Force Touch trackpads lack an actuator.
- Use the refresh button after attaching or reconnecting a Magic Trackpad or changing audio devices. The app also reconnects on wake. Haptics require compatible hardware and macOS feedback settings.
- Brightness targets the active built-in panel, falling back to the primary display with the lid closed. Hardware dimming stops at 5%. When the display cannot report brightness, **Software dimming** uses a click-through shade over the primary screen down to 25% visibility. This leaves the backlight unchanged and may appear in screen captures. Raise brightness to full (up by default, down with **Reverse vertical swipes**), pause or quit to clear it.
- Volume uses the default Core Audio output and preserves mute. Fixed-volume devices such as some HDMI outputs may show **Unavailable**.
- The app uses private MultitouchSupport, MediaRemote and DisplayServices interfaces. macOS updates can break these interfaces. The shortcut integration checks the foreground app, focused control and, for supported browsers, the focused page URL. It does not read typed text or store browsing history. Touch and playback data are processed in memory. The app has no analytics or gesture history; its only network access is the manual update check described above.

## Build and test

With Xcode or the macOS command line tools installed, run these commands in the repository root.

```sh
Scripts/test.sh
Scripts/build.sh
open dist
```

The tests exercise raw frame decoding, gesture cancellation, direction, sensitivity, level limits, corner selection, relative and direct timeline seeking, absolute-progress scrubbing, speed-dependent per-device haptics, player-shortcut routing and sessions, login-item behavior, settings persistence, version ordering, release-URL validation, update outcome checks, request construction and About-window state transitions. The build script compiles both architectures, signs the bundle, creates a ZIP, checks the extracted signature and writes a SHA-256 file. No third-party dependencies are needed.

For a hardware smoke test, play a track in a player that exposes a system timeline. With **Drag timeline** on, slide to several positions along both the top and bottom edges and confirm the player time matches the overlay. Turn it off and compare relative swipes. Then try a center-to-edge swipe and two-finger scroll. Play a QQ Music track, then a Bilibili video in Edge. Test both horizontal edges in each direction and check the player timer. Focus a search field and confirm a swipe sends no shortcut. Compare slow and fast swipes. Check pause and resume, turn off haptic feedback, and hide the icon. Reopen the app and confirm the settings persist. Open About to confirm the version number and run **Check for Updates…**.

Pushing a change to `Info.plist` on `main`, or manually running the **Package macOS app** workflow on `main`, runs the tests, builds the app and creates a `v<version>` GitHub Release with the universal ZIP and its SHA-256 file. Publishing fails if that version’s release already exists.

## Project structure

```text
Sources/
  Gesture.swift          One-finger edge gesture state machine, mapping, steps and timeline positions
  Trackpad.swift         Trackpad discovery, frame decoding and per-device haptics
  Playback.swift         Now Playing state, relative and absolute seek requests, and bounds
  PlayerShortcuts.swift  Foreground player, page and focus checks; shortcut sessions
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
Tests/main.swift         Gesture, playback, shortcut, haptics, login item, settings and update tests
Info.plist               Version, bundle identifier and minimum macOS version
.github/workflows/       Automated tests, build and release
```
