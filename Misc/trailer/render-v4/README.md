# Meadow trailer v4

Focused edit reusing v3's real dark-mode simulator capture, continuous device camera, and original music. No new simulator take or app changes.

- 0–2.65s: album artwork from Web/public/images orbits a two-line kinetic headline on dashed radar rings.
- 2.65–3.3s: transition into the full phone; the opening tab macro is removed.
- 3.3–16.6s: existing real app actions, without wordmark, superheaders, or waveform.
- 16.6–20s: website DiscoveryHero video, centered Meadow wordmark and centered “Coming soon to iOS” with an animated underline. No other end-card copy.

Hero asset is the exact URL in Web/app/components/DiscoveryHero.vue. Cached under assets/hero.mp4 for composition. The 24 fps hero is blend-interpolated to 60 fps. Album artwork is reused from the website; no BTS artwork is used in the opening. Existing soundtrack is unchanged.

Run with the same Pillow/NumPy Python runtime as v3:

```sh
python3 render.py --preview
python3 render.py
python3 render.py --vertical
```

Requires the retained render-v3 frames, events, logo, and music plus assets/hero-frames (1920px JPEGs at 60fps for the first four seconds of the hero video). Outputs are 20s H.264/AAC, 1920×1080 and 1080×1920, 60fps. v3 is preserved.
