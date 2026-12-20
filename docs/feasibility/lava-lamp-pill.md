# Lava lamp on the now-playing pill: feasibility

## 1. Bottom line

Feasible, but I recommend against the full animated version as a setting. Offer the middle ground instead: a "Tinted pill" option that washes the pill with a static (or very slowly cross-fading) gradient from the album colours, off by default. If the owner still wants the real lava lamp, ship it only as an off-by-default toggle that animates only while music is playing. The pill is small, it is drawn inside glass the system owns, and 1.2.4 is about to add more controls to it, so every extra effect there costs legibility and battery for little gain.

## 2. Feasibility and size

The animation already exists and is self-contained: `LavaLampBackground` (Meadow/Meadow/Design/LavaLampBackground.swift:32) takes a palette and an `isAnimating` flag. It is still used by the card/page panel (Views/Player/PlayerPanel.swift:145) and the onboarding tour (Views/Onboarding/Tour/TourPlayerPanel.swift:56), so nothing needs reviving.

The change would touch:
- Settings model: one new bool next to `autoCollectEnabled` (State/AppModel.swift:214 holds `settings`).
- Settings screen: one `Toggle` in Views/Settings/SettingsPages.swift (toggles live around :114, :152, :189).
- Pill: Views/Player/PlayerPillContent.swift:35 (the body is a plain HStack with no background) gets an optional background layer; Views/Player/NowPlayingAccessory.swift passes the palette (it lives on `SeedPlayer`).

Effort: tinted static option about 3 to 5 hours including testing on device; animated option about 6 to 10 hours (clipping to the glass shape, pause rules, inline form, accessibility sizes, battery checks). One extra hour for a settings test.

## 3. Risks

- Battery and GPU. The mesh is a 4x4 `MeshGradient` redrawn at 30 fps (LavaLampBackground.swift:48). It already stops for Reduce Motion, Low Power Mode and when off screen (:43). But the pill is visible almost all the time music plays, across every tab, unlike the card which is open only briefly. That makes it the most expensive place to run it. The panel code also notes the mesh was costly when resized (PlayerPanel.swift:133), so a pill that changes size (above the bar vs inline) invites the same cost.
- Legibility. The pill text is `.primary` and `.secondary` system colours that adapt to light and dark glass (PlayerPillContent.swift:36-48). The card solves legibility with a 42% black dimming layer (LavaLampBackground.swift:11). On a small light pill, that dimming would clash with the system glass look and the text colours would need to switch to white. Moving colour behind a 15pt title and a 13pt artist line, plus a play glyph, is the hard part.
- Drawing behind the glass. The pill sits in the system tab bar accessory slot, which owns the glass, size and position (NowPlayingAccessory.swift:3-8). We only supply the content inside it. Whether our own background can sit under the system glass, or only on top of it, cannot be settled from code; our content is drawn inside the glass, so anything we add reads as a layer on the glass, not a replacement for it. The inline minimized form is smaller (cover 26pt, title only, PlayerPillContent.swift:36 and :69) and would show only a sliver of the effect. The system also rebuilds the accessory on touch (commit d36d0c8), so any animation state must live outside the view or it restarts.
- Reduce Motion and Low Power Mode. Already handled inside `LavaLampBackground` (it freezes at a fixed resting layout). So with the setting on, those users would see a still gradient: this is the tinted option by another name, which argues for building the tint first.
- Build 1.2.4 controls. 1.2.4 is adding back, play and next to the pill, so horizontal room shrinks (the title already truncates to one line, :41) and more tap targets sit over the background. More controls over moving colour makes contrast checks harder, and the Large Content Viewer and accessibility text sizes (up to xxLarge, :69) add more cases.

## 4. Options

A. Off by default toggle, animated always. Most faithful to the old look. Highest battery and legibility cost. Not recommended.
B. Off by default toggle, animated only while playing, paused when paused, backgrounded, Reduce Motion or Low Power. Cuts cost a lot, and the pill is calm when nothing plays. Acceptable if the owner wants the real effect.
C. Static tinted gradient from album colours (a frozen frame of the mesh, or a soft two-colour fade on track change, using the existing 0.6s palette animation at :59). No ongoing cost, easy to keep text legible, works in the inline form. Recommended as the first step, and it can graduate to B later by flipping `isAnimating`.

Recommendation: ship C now (default off), learn from usage, and add B only if people ask for movement.

## 5. Not determinable from code alone

- Whether the system accessory lets a custom background show under or through its glass on current iOS, and how it looks in the inline form. Needs a device test on the oldest and newest supported iOS.
- Real battery and thermal cost of a 30 fps mesh in the pill over a long session. Needs Instruments (Energy Log) on device.
- Contrast of white or system text over real album art in light and dark mode.
- Why the owner removed it beyond design: the commit messages (d36d0c8, 67ac77f, 2026-10-09) say the approved Figma frames want the pill to follow system appearance "inside the accessory glass, no cover wash". They record the decision, not a measured problem. Earlier history shows the pill wash was added in 1d10c93 (2026-09-28) and the lava lamp stayed in the card from then on.
- Whether users actually want it back; nothing in the code measures this.
