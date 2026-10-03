# Meadow — Music grows here

20-second product trailer. White paper, SF, real iPhone 17 Pro Max recordings,
Meadow's botanical music-note logo, and the original 96 BPM soundtrack.

## Deliverables

- `output/meadow-trailer.mp4` — 1920×1080, 60 fps, H.264 / AAC, 20 seconds.
- `output/meadow-trailer-vertical.mp4` — separately composed 1080×1920 portrait cut.
- `output/contact-sheet-vertical.jpg` — portrait review sheet.
- `output/contact-sheet.jpg` — before/after frames at every edit boundary.
- `output/still-*.jpg` — full-size review stills.
- `raw/*.mp4` — original 1320×2868 simulator recordings.
- `output/edit.json` — source times, speed changes, copy, and zoom parameters.

## Re-render

From the repository root, with Python 3 + Pillow and Node.js installed:

```sh
npm ci --prefix Misc/trailer
python3 -m pip install Pillow
python3 Misc/trailer/render-v2/render.py --extract --preview
python3 Misc/trailer/render-v2/render.py
python3 Misc/trailer/render-v2/vertical.py
```

`--extract` rebuilds the 60 fps source frames from the five real takes. Omit it
when only adjusting layout, typography, or motion. `--preview` writes the
contact sheet and review stills without encoding a movie. Missing captures
cause a hard failure; the renderer never substitutes mock UI.

On the current machine, Pillow is available using:
`/Users/denisnadarevic/.cache/codex-runtimes/codex-primary-runtime/dependencies/python/bin/python3`.

## Re-record

Xcode 26 and an iOS 26 iPhone 17 Pro Max simulator are required. Override the
simulator UUID with `MEADOW_SIMULATOR`. Commands access CoreSimulator and may
need approval when run from a sandbox. This uses local demo data, not a server.

```sh
/Applications/Xcode.app/Contents/Developer/usr/bin/xcodebuild \
  -project Meadow/Meadow.xcodeproj -scheme Meadow -configuration Debug \
  -destination 'id=8DB07BE9-4738-4F8B-9DCE-43C4D36E5792' \
  -derivedDataPath build/trailer-dd CODE_SIGNING_ALLOWED=NO build
python3 Misc/trailer/render-v2/capture.py --setup
python3 Misc/trailer/render-v2/capture.py --scene explore
python3 Misc/trailer/render-v2/capture.py --scene seed
python3 Misc/trailer/render-v2/capture.py --walk
python3 Misc/trailer/render-v2/capture.py --scene plant
python3 Misc/trailer/render-v2/capture.py --scene garden
python3 Misc/trailer/render-v2/capture.py --scene feed
```

Allow the initial demo-world artwork to finish loading before recording.
Inspect every take before reusing the source trims: catalog and image loading
have variable latency. The existing demo world persists, so repeated planting
consumes its normal weekly allowance. The walk visits six real seed offsets;
collection still uses the app's normal 50 m rule. It never edits the database.
Setup changes the simulator's Meadow settings and simulated GPS/status bar.

## Edit

| Seconds | Picture |
| --- | --- |
| 0–2.5 | Botanical note grows; real Meadow wordmark resolves |
| 2.5–5 | Explore map with real album-art seeds |
| 5–7.5 | Deliberate close-up of the expanded Liquid Glass seed sheet |
| 7.5–10 | Real song search, results, and confirmation transition |
| 10–12.5 | Note, Plant Seed Here, and successful planting |
| 12.5–15 | Six genuinely collected songs in Garden |
| 15–17.5 | Toronto feed, real portraits and concert photo |
| 17.5–20 | Meadow logo, Coming soon to iOS, fade to paper |

The two planting segments use modest time compression. All camera curves use
quartic easing or smoothstep. The phone frame is composited around real screen
pixels; the Dynamic Island and glass UI are recorded from the simulator.

## Assets and checks

- Logo: `Web/public/meadow-logo.svg`, unchanged geometry, recolored deep green.
  `logo.png` is a high-resolution raster export for Pillow compositing.
- SF system font: `/System/Library/Fonts/SFNS.ttf` (macOS).
- Music: `../audio/music.wav`, original code-synthesized cue; see its
  `STRUCTURE.txt` and `synth.js`. No app preview audio is mixed into the trailer.
- App demo media: existing Unsplash fixture photos and iTunes album artwork.
- Reference post loaded, but its player reported “Unable to play media.” The
  design follows the owner's written direction in `TRAILER.md`.
- Debug build passed after correcting an existing CGFloat/Double ambiguity in
  `MediaViewer`. Recording helpers remain behind `#if DEBUG`.
- Boundary stills reviewed for copy, artwork, photos, full seed detail, populated
  Garden, planting success, and the actual Meadow end logo.
