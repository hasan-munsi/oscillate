# Oscillate

A Dynamic Island for the Mac. Lives in the notch, or draws its own island on displays that
don't have one.

**Status: phase 1.** The island exists, positions itself correctly on every display, and
expands on hover. The features go in next.

## Why

Inspired by [Halo](https://halo-mac.com/), rebuilt from scratch so the code is readable and
the permissions are accounted for. Deliberately **not** copying three of Halo's features:

- **Lyrics** — needs a network service, and this app doesn't make network requests
- **Per-app volume** — possible via Core Audio process taps, but it's a project in itself
- **AI agent approvals** — too bespoke and too brittle to maintain

## Planned

| Phase | Feature | State |
|---|---|---|
| 1 | Island shell, multi-display, hover expand | **done** |
| 2 | Now playing + media controls | next |
| 3 | File shelf with AirDrop, clipboard history | |
| 4 | Battery, calendar, timers, downloads, screenshots | |
| 5 | Dictation (hold a key, speak, text appears) | |
| 6 | Notifications in the island | |
| 7 | External monitor brightness (DDC/CI) | deferred |

## Design decisions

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

**No network code.** Nothing in the app opens a socket, and phase 2 will keep it that way:
now-playing will come from MediaRemote rather than a web service, with a silent fallback if
Apple closes that door. No AppleScript either, so no per-app Automation prompts.

## Permissions

Phase 1 needs **none**. Later phases will: dictation needs Speech Recognition, and
notifications need Accessibility. Each will be requested only when you turn that feature on.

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
  Notch/NotchGeometry.swift    where the island sits, per screen
  Notch/NotchPanel.swift       borderless panel + click passthrough
  Notch/NotchManager.swift     one island per screen, pointer sampling
  Notch/NotchController.swift  one screen's panel and its state
  Views/NotchShape.swift       the outline, with concave shoulders
  Views/NotchRootView.swift    what's drawn inside
scripts/build.sh
```

## License

MIT.
