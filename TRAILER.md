# Meadow app trailer: brief for the next build

You are making a 20-second trailer for **Meadow**, an iOS app for discovering music tied to places. People walk around their city, find songs that others have "planted" at real locations, collect them, and plant their own. You have full access to this repo, Xcode, and the iOS Simulator on a network without a TLS-inspecting proxy, so you can record the real app.

A first version (v1) was already made. The owner reviewed it and **rejected its visual direction**. Read section 1 before anything else.

---

## 1. Owner feedback on v1 (the most important section)

v1 was a Three.js render: a procedural titanium iPhone spinning over a fully 3D dawn meadow, with rolling hills, thousands of grass blades, wildflowers everywhere, a petal vortex, and liquid-glass titles. The app screens were stand-ins because the real recordings were blocked (see section 6). Stills are in `Misc/trailer/render-v1/contact-v1.png`.

What the owner said, in substance:

- **The full meadow background is overused and not wanted.** The whole frame being grass, flowers and hills felt like too much.
- **The reference is this X post:** https://x.com/capythanh/status/2102823326427365818. Watch it before designing anything. The previous model could not open it (X returned HTTP 402), so the notes below come from the owner's description, not a viewing:
  - a **white background**
  - **simple, restrained animation**
  - **zoom-ins on specific parts of the iOS app**: the camera moves into the real UI to show a feature, instead of the phone flying around a scene.
- **The meadow should be a subtle, symbolic reference**, not scenery. Think of a single leaf, a small sprout, a light green wash, or a petal that turns into a seed marker. A motif, not a landscape.
- **The target feel: "almost like a trailer made by Apple themselves"** for an app about discovering music. Calm, precise, confident, lots of white space, product first.
- The owner appreciated the effort. The problem is direction, not polish.

### What this means in practice

| v1 did | v2 should do |
|---|---|
| Full 3D meadow scene behind everything | Clean white (or very light) canvas; meadow appears only as a small motif |
| Phone spins, flies, tilts constantly | Few, deliberate phone moves; motion goes into the UI itself |
| Stand-in app screens | **Real recordings of the real app** (you can do this now) |
| Many particles, bursts, confetti swirl | Maybe one or two restrained "moments", such as a seed marker popping in or a single leaf |
| Busy titles over a busy background | Short, large SF Pro lines in generous white space, one idea per shot |

---

## 2. Required elements (from the owner's original brief, still valid)

- **Length:** 20 seconds.
- **Device:** a realistic modern iPhone Pro Max (iPhone 17/18 Pro Max style: flat titanium edges, Dynamic Island). A clean render or Apple-style device frame is fine; it does not need to spin.
- **Content:** the main actions of the app, shown with zoom-ins and "popping" UI moments (see section 4).
- **Real media in the app:** avatars and post photos are real photos (already set up; see section 5).
- **Colors:** Meadow's own palette (section 3).
- **Font:** SF Pro (SF Pro Display for headlines).
- **Liquid Glass:** the app is built on iOS 26 Liquid Glass. Show it off, ideally through the real UI (the floating tab bar, glass buttons, the seed sheet), not fake CSS glass laid on top.
- **Logo:** the real Meadow logo, `Web/public/meadow-logo.svg`. **Never** `meadow-plus-logo*.svg`; that is the paid tier, which is not shipping.
- **End card:** "Coming soon to iOS".
- **Music:** no copyright risk. An original track synthesized in code already exists (section 7). You may improve or replace it, but anything new must be original or clearly royalty-free with a license you can cite.
- Do not use Apple's logo or trademarks in a way that implies endorsement.

---

## 3. Brand

- Primary green `#389e4b`, bright green `#42c77a`, deep green `#1a5938`
- Ink `#1d2c23` / `#222a25`, paper `#fefefd`, muted `#737a75`, border `#e7eae6`
- The app uses Theme colors in `Meadow/Meadow/Design/Theme.swift` (`meadowGreen`, `deepGreen`).
- Headlines: SF Pro Display, weight 500 to 600, tight tracking (about -0.03em), dark ink on white.
- The marketing site, `Web/` (Nuxt), shows the brand in use: calm white page, soft green accents, rounded glass header. Match that tone rather than inventing a new one.

---

## 4. Suggested structure (adapt it to the reference video)

The rhythm below is a starting point. If the reference video suggests a different rhythm, follow the reference.

1. **0 to 2 s:** white. A small leaf or sprout draws in, then resolves into the Meadow logo.
2. **2 to 5 s: Explore map.** The phone arrives front-on. Zoom into the map as seed markers (real album art) pop in around the blue dot. Line: "Songs, planted in places."
3. **5 to 8 s: Seed detail.** Zoom onto a marker, and the Liquid Glass seed sheet rises with the song, the planter's note, likes, and distance. Line: "Walk to discover."
4. **8 to 11 s: Plant.** The search types a song, the confirm screen appears, then "Plant Seed Here". One restrained moment: a single sprout or leaf rises from the pin. Line: "Leave one behind."
5. **11 to 14 s: Garden and profile.** The songs you collected, with where you found them. Line: "Keep every song you find."
6. **14 to 17 s: Meadow feed.** Real photos and avatars, with likes. Line: "See what your city is planting."
7. **17 to 20 s: End card.** The logo on white, "Coming soon to iOS", and a single green leaf as the only flourish. Fade out.

Cuts on the beat. v1's music is 96 BPM (beat 0.625 s, bar 2.5 s). If you keep that track, keep the cuts on its bars.

---

## 5. The app: how to get it into a recordable state

### Project

- Xcode project: `Meadow/Meadow.xcodeproj`, scheme `Meadow`. It needs Xcode 26+ and iOS 26+. It has no third-party dependencies.
- Bundle ID: `com.dnadarevic.Meadow`.
- Read `Meadow/README.md` for the feature overview.

### Demo world (no server, no sign-in)

Debug builds can run against a local mock backend that scatters about 12 real songs (iTunes Search API artwork and previews) around the first GPS fix. Settings are JSON in UserDefaults under `meadow.settings`. Write them before launch so the app skips onboarding and uses the mock:

```sh
D=<simulator UDID>   # an iPhone 17 Pro Max (or newer) simulator
xcodebuild -project Meadow/Meadow.xcodeproj -scheme Meadow -configuration Debug \
  -destination "id=$D" -derivedDataPath build/dd build
xcrun simctl install $D "$(find build/dd -name Meadow.app -path '*iphonesimulator*' | head -1)"
HEX=$(printf '%s' '{"hasOnboarded":true,"usesMeadowServer":false,"analyticsEnabled":false,"mapLook":"meadow"}' | xxd -p | tr -d '\n')
xcrun simctl spawn $D defaults write com.dnadarevic.Meadow meadow.settings -data $HEX
xcrun simctl privacy $D grant location-always com.dnadarevic.Meadow
xcrun simctl location $D set 43.6474,-79.4135      # Trinity Bellwoods, Toronto
xcrun simctl status_bar $D override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
```

The mock database persists in the app container at `Library/Application Support/meadow-mock.json`. Delete it, or uninstall and reinstall, to reseed the world after changing fixtures.

### Real media (already done, uncommitted on the original machine)

- `Meadow/Meadow/Services/MockFixtures.swift` has `demoPhoto(_:width:height:)`, which returns Unsplash photos (free under the Unsplash License). It covers:
  - persona avatars, the crowd avatars (`crowdPortraits`), and your own avatar
  - post photos (`postPhotos`: concerts, a string-lit patio, a forest path, poppies, a sunset field)
- `MockBackend.demoMedia` uses these photos for feed posts in place of the old generated gradients.
- `demoPhoto` prefers a local file named `demo-<id>-<w>x<h>.jpg` in the app's `ProfileMedia` folder. That fallback only existed because the original machine's proxy blocked Unsplash inside the simulator. On a normal network it isn't needed, and you may remove it.
- Check in the simulator that avatars and feed photos actually load before recording.

### Autopilot (debug-only, for repeatable recordings)

The simulator can record but cannot tap. `Meadow/Meadow/App/Autopilot.swift` adds a launch environment variable:

```sh
SIMCTL_CHILD_MEADOW_AUTOPILOT=<scene> xcrun simctl launch $D com.dnadarevic.Meadow
```

The scenes, handled in `MainTabView.runAutopilot()` in `Meadow/Meadow/App/RootView.swift`:

- `explore`: stays on the map.
- `seed`: opens the most-liked seed that has a note. It *should* then expand the sheet to `.full` with `model.seedPlayer.set(.full)`. That edit was prepared but blocked from being applied, so check whether it is there.
- `plant`: opens the plant sheet. `MusicSearchSheet` then types `Autopilot.plantQuery` letter by letter and opens the confirm screen for the first result. The query was "Golden Hour", whose artwork looked grey and dull; switch it to something with vivid cover art. Consider also auto-confirming "Plant Seed Here" to capture the planting animation.
- `garden`, `feed`, `profile`: switch to that tab.

**Known gap:** the garden and profile are empty, because the demo user has collected nothing. Do **not** bypass the app's collect range check. Use the app's real mechanics instead: the app auto-collects seeds within 25 m, so move the simulator GPS past the seed coordinates (`xcrun simctl location $D start` with waypoints near the offsets in `MockFixtures.nearbyBlueprints`), or use the debug "Simulate walk" on the Explore map.

If some Autopilot code is not on the machine you're using, recreate it from this description. Keep everything inside `#if DEBUG`.

### Recording

```sh
xcrun simctl io $D recordVideo --codec h264 --force raw/<scene>.mp4 &   # stop with SIGINT
```

Record each scene from a fresh launch and trim off the first ~2.5 s, which is the home screen and launch. Recordings come out at 1320×2868. For zoom-ins, record at full resolution and crop and scale in the edit; that keeps the zooms sharp.

---

## 6. What went wrong in v1 (don't repeat it)

- **Zscaler TLS interception** on the original machine meant the simulator couldn't load remote images, so the feed and avatars were grey. You're on a clean network, but still check that images load in a test screenshot.
- The first recordings showed a **collapsed seed pill instead of the open sheet**, an **empty garden** and an **empty profile**. Check a contact sheet of every take before editing, for example: `ffmpeg -i take.mp4 -vf "fps=1,scale=180:-2,tile=12x1" sheet.png`.
- **The visual direction:** see section 1.

---

## 7. Assets and tools from v1 (in `Misc/trailer/`)

- `audio/music.wav`: an original 20.0 s track, 48 kHz stereo, D major, 96 BPM, 8 bars. It uses a pad, a kalimba hook, soft kick and shaker, chimes at 1.25 / 4.4 / 9.375 / 18.125 s, a riser in bar 7, and a resolved final chord. Loudness is -14 LUFS, true peak -2.2 dBTP. It was synthesized from scratch in `audio/synth.js`, so there are no samples and no copyright risk. `STRUCTURE.txt` describes it. It is warm and slightly busy; for an Apple-like cut, a sparser arrangement (pad plus a few plucked notes, lighter drums) may fit better. Regenerate with `node synth.js raw.wav`, then loudnorm with ffmpeg.
- `render-v1/`: the v1 Three.js renderer.
  - `scene.js` exposes `window.renderFrame(i)`. `render.cjs` drives headless Chromium through Playwright, frame by frame and deterministically, then encodes with ffmpeg. It rendered 1200 frames at 1920×1080, 60 fps, in about 4 minutes on Apple Silicon, with WebGL through ANGLE/Metal.
  - `render.cjs` has an absolute Playwright path (`PW_PATH`). Point it at your install.
  - Worth keeping: the frame-accurate render loop and the procedural iPhone model, if you want a 3D device. Worth dropping: the meadow environment.
  - Clips are read from `clips/<name>/frame_%04d.jpg`.
- `render-v1/STORYBOARD-v1.md`: the v1 shot list, for reference only. Section 4 of this file replaces it.
- Tools: `npm i ffmpeg-static three` gives a working ffmpeg and Three.js without Homebrew. Any toolchain is fine: Remotion, After Effects-style compositing in code, or plain ffmpeg with cropping and scaling. A 2D approach (device frame PNG plus real screen recordings, animated with eased transforms on white) may get closer to the reference than 3D.

---

## 8. Quality bar and checks before handing back

- 1920×1080 (plus a 1080×1920 vertical cut if cheap), 60 fps, H.264 with AAC, exactly 20 s.
- Every app screen is a real recording of this app. Nothing is mocked in the edit.
- Before encoding the full video, render and review stills at every shot boundary. Check that:
  - no text is cut off or caught mid-animation at a shot change
  - the logo is the real Meadow logo, at end-card size
  - images in the app actually loaded (no grey placeholders)
- Ease every motion (spring or exponential out). No linear moves, no constant spinning.
- Keep one idea per shot and lots of white space. When unsure, remove something.
- Report back: the output path, how to re-render, and a contact sheet.
