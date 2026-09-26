# Meadow v3 — Your city. Your soundtrack.

A 20-second, 60 fps product reel made from **one uninterrupted dark-mode iPhone
17 Pro Max recording**. The app changes screens inside one persistent device.
There are no replacement UI screens, separate screenshot slides, or per-scene
camera resets.

## Outputs

- `output/meadow-trailer-v3.mp4` — 1920×1080, H.264 + stereo AAC.
- `output/meadow-trailer-v3-vertical.mp4` — separately composed 1080×1920 version.
- `output/contact.jpg`, `output/contact-vertical.jpg` — review sheets.
- `output/timeline.json` — exact source retiming and the continuous camera path.
- `output/verification.json` — decoded media checks.
- `raw/reel.mp4` — original 1320×2868 recording.
- `raw/events.json` — timestamps emitted by the app at real actions.

## What changed from v2

The opening is an immediate macro shot of the native glass tab bar. Fast lens
moves pull back to the rotating map, push into the expanding seed sheet, travel
to the live search field, move from the selected song to the planting button,
then follow real Garden/feed scrolling. The final phone settles into a larger
brand composition, with the logo, a two-line headline, a launch pill, and an
expanding green music-ring motif.

All camera coordinates come from one continuous timeline, interpolated with a
quintic curve with continuous position, velocity, and acceleration. Rapid moves
use temporal supersampling for motion blur. Screen time is retimed through a
monotone cubic curve: it never jumps backward or cuts to another take. Native
view switches remain the real app's view switches.

The new original cue is 120 BPM: synthesized kick, clap, hats, syncopated bass,
FM plucks, chord stabs, camera swishes, and a final resolve. No samples or app
music previews are included. `soundtrack.py` is the complete composition source.

## Re-render

Python needs Pillow and NumPy. FFmpeg comes from the parent npm package.
The renderer uses macOS's installed SF font.

```sh
npm ci --prefix Misc/trailer
python3 Misc/trailer/render-v3/soundtrack.py
Misc/trailer/node_modules/ffmpeg-static/ffmpeg -y \
  -i Misc/trailer/render-v3/original-raw.wav \
  -af 'loudnorm=I=-14:TP=-1.2:LRA=9' -ar 48000 -t 20 \
  Misc/trailer/render-v3/music.wav
python3 Misc/trailer/render-v3/render.py --extract --preview
python3 Misc/trailer/render-v3/render.py
python3 Misc/trailer/render-v3/render.py --vertical
python3 Misc/trailer/render-v3/verify.py
```

On this machine the Python runtime with the required packages is:
`/Users/denisnadarevic/.cache/codex-runtimes/codex-primary-runtime/dependencies/python/bin/python3`.
Use it in place of `python3` for rendering/audio generation.

`--extract` prepares JPEG frames from the original recording. Omit it when
changing only the camera or artwork. `--preview` renders stills without video.
Keep the `raw/` directory with this project if copying it elsewhere: missing
recordings cause failure, never a mock-screen fallback.

## Re-record

Use Xcode 26+, the Meadow Debug scheme, and the iPhone 17 Pro Max simulator.
Build into `build/trailer-dd`, install, then run:

```sh
python3 Misc/trailer/render-v3/capture.py
```

Override its UUID with `MEADOW_SIMULATOR`. The script sets dark appearance,
Trinity Bellwoods GPS, and a 9:41 status bar. It records the `reel` debug scene
and saves the app's action timestamps alongside the original video. It uses
`CLOCK_MONOTONIC_RAW` to match Swift's system uptime.

Prerequisite: a local demo world with onboarding skipped, actual loaded media,
and remaining planting allowance. The earlier v2 `capture.py --setup` sets up
the demo world. `prepare_fresh_demo.py` preserves the used mock database in
`raw/demo-before-fresh.json` and beside the original in the simulator, then lets
the backend create a fresh demo world and walks all twelve seed coordinates.
It refuses to overwrite an existing backup. The delivered take uses that fresh
world, with the normal planting allowance intact. The app's normal five-drop weekly limit still applies; each
successful take plants one song. No collection or allowance rule is bypassed.

`collect.py` walks GPS through six additional real fixture coordinates; the
v2 `--walk` route covers the first six. Use those once when preparing an empty
Garden. They change simulated location; they do not edit collections directly.

The debug reel:

1. Moves the MapKit camera in and out.
2. Opens M83's seed, expands the actual glass sheet, and likes it.
3. Types a Dua Lipa search, selects a real result, types a note, and plants.
4. Switches to Garden and scrolls the actual collected songs.
5. Switches to the city feed, scrolls to photo posts, likes a post, and scrolls on.
6. Returns to the map for the ending.

The driver refuses mutations against the Meadow server. All scripted app
interactions are `#if DEBUG`. Navigation remains the native iOS 26 tab bar;
its translucent dark-mode material is captured directly from the simulator.

## Provenance and checks

- Real logo geometry from `Web/public/meadow-logo.svg`, deep-green color.
- iTunes cover art and existing Unsplash fixture photos are displayed by the app.
- The inspected demo catalog contains **zero BTS tracks** (below the requested
  maximum of two); no BTS audio is used.
- Reference: https://x.com/capythanh/status/2102823326427365818 . The player was
  recovered and its macro bezel/UI framing and wide pullback were inspected.
- Source time is checked to increase across all 1,200 output frames.
- Camera positions are checked on both sides of every keyframe for continuity.
- Build, boundary stills, native glass, loaded media, collection, planting,
  encoded duration, frame count, codec, and audio format are checked separately.

Large captures, extracted frames, and generated output are ignored by Git but
remain on disk with the project. v2 outputs are preserved for comparison.
