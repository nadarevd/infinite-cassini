# App icon

Source for the Meadow app icon ("Glass Mark", Default), designed in the Figma
file's Component Library page as `Meadow/App Icon › Direction=Glass Mark, Mode=Default`.

- `meadow-icon-1024.png` — the flattened 1024 × 1024 master, opaque RGB. This is
  what `Assets.xcassets/AppIcon.appiconset/AppIcon.png` ships.
- `background.svg` — layer 1 for Icon Composer: the vertical green gradient.
- `mark.svg` — layer 2 for Icon Composer: the Meadow mark in plain white, at its
  position on the 1024 canvas.

The two SVGs carry no shadows, highlights or rim on purpose. In iOS 26 the
system renders the Liquid Glass effects and the dark, clear and tinted
appearances from the layers; baking them in would double them.
