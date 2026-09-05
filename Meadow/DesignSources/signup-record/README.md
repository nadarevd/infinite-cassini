# Signup record

`SignupDisc` in the asset catalog is a bake of `disc.svg`, the record from the
design with **the label and spindle removed on purpose**.

Those two are drawn live in `SignupRecord` instead, because the label is where
the person's photo goes — a record label carries the artwork, and baking it
would have meant a picture of a record rather than theirs.

Proportions are taken from the source's 744pt canvas and are named in
`SignupRecord`:

| part          | source            | fraction of the disc |
|---------------|-------------------|----------------------|
| label         | 250 of 744        | 0.336                |
| label stroke  | `#004010`         | —                    |
| spindle       | 19 of 744         | 0.0255               |

The disc is baked rather than drawn because it is not shapes: the sheen is four
wedges under `feTurbulence` + `feDisplacementMap` + a blur, and a diamond
gradient sits over the whole face. None of that has a SwiftUI equivalent, and
Xcode's asset-catalog SVG renderer ignores filters entirely.

To re-bake after a design change, render the SVG in a browser at 744×744 on a
transparent background and export at 1×.
