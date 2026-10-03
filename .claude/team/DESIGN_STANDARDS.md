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
   frosted panels that hide nothing. Liquid Glass belongs only where iOS puts
   it (bars, sheets, floating controls).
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
  afterthought.

## Research

Before designing a new component or screen, look at how strong products solve
it: Mobbin, Collect UI, Dribbble, Apple's own apps, the Apple Design Awards.
Record the 2 or 3 references you used, with links, in the hand-back. Take the
idea, never the pixels.

## The Figma file

- File `DiN66sfNtkYQWpypjr1vu7`.
- Pages are named `Meadow/<Area>`. Components live in `Component Library`.
- Frames are 402×874, with **no iPhone bezels**.
- Use the `Meadow Colors` variables and `iOS/…` text styles. Add a variable
  rather than hardcoding a colour.
- Keep originals. Put a redesign in a new labelled row ("v2") below.
