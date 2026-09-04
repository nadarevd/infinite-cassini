# Welcome backdrop

`WelcomeField` in the asset catalog is a bake of `ellipses-blur.svg`, cropped to
the design's 440×956 window and rendered at 2×.

The window is at **(643.735, 813.22)** in the SVG's 1612.68×2413.13 canvas — the
SVG is one group of ten shapes under a single `feGaussianBlur stdDeviation="67.35"`,
and the phone frame looks at the middle of it.

It is baked rather than drawn because:

- SwiftUI's `.blur(radius:)` is not SVG's `stdDeviation`. Matching the design's
  67.35 needs a radius near 33.7, and even then it is an approximation.
- Xcode's asset-catalog SVG renderer ignores filters, so shipping the SVG draws
  hard-edged shapes.
- It takes a full-screen 67pt blur off the first screen anyone ever sees.

`lines.svg` is the grid on top. That one stays vector, drawn in
`WelcomeBackdrop.grid` — hairlines have to stay crisp, and it is a 472-wide
artboard, so it sits at x = −16 relative to the 440 frame.

To re-bake after a design change, render the SVG in a browser at 440×956 with
`overflow: visible`, positioned at the offset above, and export at 2×.
