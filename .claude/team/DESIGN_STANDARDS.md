# Design standards

The designer and the marketing agent hold their work to this file and reject
their own work when it fails it. The owner's bar: professional work that a
senior iOS designer would respect. No "AI slop".

## Patterns to reject

Run this list against every frame before handing it back. One hit means you
fix it or explain why it is right in this exact case.

1. **The default card.** A lighter rounded rectangle around content because
   content "needs a container". Use space, type, alignment and dividers first.
2. **Glow and blur as decoration.** Outer glows, coloured drop shadows,
   frosted panels that hide nothing. Liquid Glass belongs where iOS puts it
   (bars, sheets, floating controls, the Now Playing pill) and at a healthy
   level: a screen has a few glass surfaces, never glass on glass, never glass
   as the background of ordinary content.
3. **Monospace for flavour.** Mono type only for real code or tabular figures.
4. **Explanation subtext.** A grey line under every title or row explaining
   it. If the UI needs a caption, the UI is unclear: fix the UI.
5. **Superscript and subscript decoration.** Badges, tiny labels and
   "NEW"-style stickers that are not real information.
6. **Gradient everything.** Gradient text, gradient buttons, gradient borders.
7. **Emoji as icons**, and icons as decoration next to every label.
8. **Symmetry by default.** Everything centred, every section the same height.
9. **Filler copy.** "Unlock your potential", "seamless", "elevate".
10. **Two greens.** One accent, used for one meaning.

## What good looks like

- Native first: HIG, SF Symbols, system type ramp, standard controls and
  navigation. Deviate once per screen at most, on purpose.
- Hierarchy from type size and weight, not from boxes.
- One clear primary action per screen.
- Real content (real album art, real-looking names), never lorem ipsum.
- Every state drawn: empty, loading, error, filled, disabled.
- Dark mode is Apple's system black and greys. Light mode is real, not an
  afterthought. Owners use both: every new frame is drawn in **both** modes,
  and both are checked before hand-back.
- Type ramp, spacing scale and radii come from what Meadow already uses
  (`Design/DesignSystem.swift` and the Figma variables). Read them; do not
  invent a new scale.

## Research

Before designing a new component or screen, look at how strong products solve
it: Mobbin, Collect UI, Dribbble, Apple's own apps, the Apple Design Awards.
Record the 2 or 3 references you used, with links, in the hand-back. Take the
idea, never the pixels.

## The order of work

1. **Reuse.** Look in `Meadow/Components` and the `Meadow/*` pages for a
   component or pattern that already solves it.
2. **Research** (only if nothing fits). See Research above.
3. **Design in Figma**, every state, both modes.
4. **Look at it yourself.** Screenshot every frame and check it for
   overflow, overlap, clipped text, misalignment, inconsistency with the
   rest of Meadow, and the reject list.
5. **The owner approves** anything a user will see, in chat, before any code
   is written. Only a bug fix that changes no pixel skips this step.
6. Then the engineer builds it, matching the approved frames.

## Figma is the record

Figma describes the app as it really behaves, not only how it looks:

- A feature change updates its frames in the same release.
- A bug fix that changes behaviour gets an annotation on the affected frame,
  even when no pixel moves. Example: "Song search: keyboard dismisses on
  return, on scroll, and when a preview starts (0.2.0)."
- Interactions are written next to the frames they belong to: gestures,
  transitions between states, keyboard behaviour, what a tap opens.

## The Figma file

- File `DiN66sfNtkYQWpypjr1vu7`. Work **only** on pages named `Meadow/*`;
  the other pages belong to unrelated projects.
- Pages are named `Meadow/<Area>`. Shared components live on
  **`Meadow/Components`**, Meadow's component library. Build it up as you
  go: when a frame needs a control that exists elsewhere as a one-off, move
  it into `Meadow/Components` as a component and use instances. The older
  `Component Library` page stays as it is until everything has moved.
- Frames are 402×874, with **no iPhone bezels**.
- Use the `Meadow Colors` variables and `iOS/…` text styles. Add a variable
  rather than hardcoding a colour.
- Keep originals. Put a redesign in a new labelled row ("v2") below.
