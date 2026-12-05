# Oscillate

A Dynamic Island for the Mac. Lives in the notch, or draws its own island on displays that
don't have one.

All panes are built. See *Verified* below for what has actually been exercised.

## Why

Inspired by [Halo](https://halo-mac.com/), rebuilt from scratch so the code is readable and
the permissions are accounted for. Deliberately **not** copying three of Halo's features:

- **Lyrics** — needs a network service, and this app doesn't make network requests
- **Per-app volume** — possible via Core Audio process taps, but it's a project in itself
- **AI agent approvals** — too bespoke and too brittle to maintain

## Features

| Pane | What it does | Permission |
|---|---|---|
| **Now playing** | Title, artist, artwork, scrubber, transport | none |
| **Shelf** | Drop files to park them, drag out again, AirDrop the lot | none |
| **Clipboard** | Recent copies, click to re-copy. Memory only | none |
| **Timer** | Focus/break timer on a wall-clock deadline | none |
| **Battery** | Charge, charging state, time remaining | none |
| **Calendar** | Next few events | Calendar, on request |
| **Downloads / screenshots** | What just landed | Folder access, on request |
| **Dictation** | Hold F5, speak, text is typed at the cursor | Mic + Speech + Accessibility |
| **Notifications** | Recent notifications in the island | Full Disk Access |
| **Display brightness** | External monitors over DDC/CI | none |

Not built, deliberately: **lyrics** (needs a network service), **per-app volume** (a project in
itself), **AI agent approvals** (too bespoke to keep working).

Nothing is on at first launch except the permission-free panes. Every prompt is triggered by
you switching a pane on, never by starting the app.

## Design decisions

**The island opens on a dwell, not on contact.** Opening the moment the pointer touched the
notch meant it fired constantly while reaching for the menu bar or the traffic lights. The
pointer now has to rest there for ~0.9s (adjustable in Settings, 0.2–1.5s). Leaving closes it
after a 0.25s grace, enough to survive a wobble at the boundary without feeling sticky.

**The expansion is a reveal, not a resize.** The content is laid out once at full size and
then clipped by the island shape, so growing the shape uncovers content that is already in
place instead of re-laying-out a view tree mid-animation. One spring drives size and corner
radii together; the content fades in 80ms behind the shape so text never spills out of an
island still too small to hold it.

**Hover is sampled, not monitored.** The obvious approaches — SwiftUI `onHover`, an
`NSTrackingArea`, or `NSEvent` global monitors — are each unreliable or permission-sensitive
here. The panel is mostly transparent and passes clicks through, which breaks view-level
hover at the edges, and global event monitors are a permission path not worth taking just to
show an island. So `NotchManager` samples `NSEvent.mouseLocation`, which needs no permission
at all.

Sampling is adaptive: 200ms while the pointer is far from the top of the screen, 40ms once
it's within 220pt. Measured idle cost is **0.1% CPU**.

**The panel never resizes.** Each screen gets one fixed 680×260 panel pinned to the top edge;
the island is drawn inside it and animates. Resizing a window per frame is slow and makes
hover boundaries jitter. Because most of that panel is transparent, `PassthroughContentView`
overrides `hitTest` so only the island itself takes clicks — everything else falls through to
whatever is underneath.

**Notch geometry is measured, not hardcoded.** Notch width differs across MacBook models, so
`NotchGeometry` derives it from `safeAreaInsets` and the screen's auxiliary top areas. On this
machine that resolves to 185×32pt at x=663. Screens with no notch get a 190×32pt island drawn
at top centre.

**No network code.** Nothing opens a socket. Now-playing comes from MediaRemote, not a web
service. Dictation is pinned to `requiresOnDeviceRecognition = true`, so audio never reaches
Apple's servers — if the on-device model is missing, dictation refuses rather than silently
falling back to the cloud. No AppleScript either, so no per-app Automation prompts.
`scripts/verify-offline.sh` enforces all of this.

**Now playing degrades instead of breaking.** Apple has been restricting MediaRemote, and an
unentitled app can get an empty dictionary rather than an error. `NowPlayingCenter` notices
that — empty metadata while CoreAudio reports audio actually flowing — and falls back to
naming the app that is playing, which needs no permission at all.

**Nothing touches a protected folder on the main thread.** `~/Downloads` and `~/Desktop` are
TCC-protected: the first access blocks until the user answers a prompt. Doing that during
launch deadlocked the app before it finished starting, so `FolderWatcher` does every
filesystem call on a background queue, and folder watching is off until asked for.

## Permissions

A fresh install asks for **nothing**. Each prompt is triggered by switching a pane on:

| Pane | Asks for |
|---|---|
| Calendar | Calendar access |
| Downloads / screenshots | Downloads and Desktop folder access |
| Dictation | Microphone, Speech Recognition, and Accessibility (to type) |
| Notifications | Full Disk Access — the heaviest ask here, and the only undocumented one |

Everything else — the island, media, shelf, clipboard, timer, battery, display brightness —
needs no permission at all.

## Build

Needs full Xcode (Command Line Tools alone cannot build an `.xcodeproj`):

```bash
sudo xcode-select -s /Applications/Xcode.app
./scripts/build.sh
```

Output lands in `build/Oscillate.app`. Ad-hoc signed, so rebuilding changes the signature.

## Layout

```
Oscillate/
  Notch/          geometry, panel, pointer sampling, per-screen controllers
  Media/          MediaRemote bridge, CoreAudio fallback, now-playing state
  Features/       clipboard, shelf, battery, focus timer, folder watching
  Dictation/      push-to-talk hot key, on-device speech, text typing
  Notifications/  Notification Center store reader
  Display/        DDC/CI brightness over IOAVService
  Views/Panes/    one view per pane
scripts/build.sh            universal build, bundle checks, zip, sha256
scripts/verify-offline.sh   the no-network check
```

## License

MIT.

## Verified

Checked on a MacBook Pro (M4, macOS 26.3.1) with an external display attached:

- Launch completes cleanly; islands composite on **both** displays at the right coordinates
  (built-in `375,0 761×360`; external `381,-1080 760×360`), confirmed through WindowServer
- Notch geometry read from the hardware: `185×32pt at x=663`
- Hit-test math passes 11 boundary cases, including holding hover while the pointer moves
  down out of the notch
- Idle cost: ~0.2% CPU, 88MB
- Expanded island is 452×210pt — roughly half the area of the first attempt
- `scripts/verify-offline.sh` passes

Not yet exercised, because each needs a human or a permission grant: the hover gesture
itself, dictation, notifications, calendar, and DDC/CI against a monitor that accepts it.

### A bug worth recording

The first build of the full feature set hung at launch. The island logged as created and the
process looked alive, but nothing rendered and no deferred work ran. `sample` put the main
thread inside `applicationDidFinishLaunching` → `contentsOfDirectoryAtURL` → `open()`, parked
indefinitely on `~/Downloads`.

That folder is TCC-protected. macOS wanted to show a consent prompt; a background agent could
not present one; `open()` never returned. Hence the rule above: no filesystem work on the main
thread, and no protected folder touched until the user opts in.
