# Sound Seed UI Context

## Purpose

This document captures the visual philosophy, UI system direction, and codebase-specific audit for Sound Seed so future redesign work stays consistent.

It is not only a moodboard summary.
It is the working reference for:

- theme tokens
- typography rules
- component architecture
- page-level redesign decisions
- what to preserve from the current app
- what to stop doing

## Core Thesis

Sound Seed should feel like a modern instrument panel built inside a living garden.

The product is about discovery, movement, atmosphere, memory, and music left in physical space. The design therefore cannot be generic SaaS-dark, generic neon-cyber, or a playful social app skin.

It should communicate all of this at once:

- modernism
- simplicity
- control
- friendliness
- spatial awareness
- a subtle natural undertone

The visual balance is:

- 80% restrained system UI
- 20% organic accent and atmosphere

The nature influence should not turn the app into a literal forest theme.
It should appear in selective moments:

- lush gradients
- moss/sea-green accenting
- map and terrain references
- gentle atmospheric glows
- icon and badge moments that hint at seeds, growth, or cultivation

The product should feel compact but never cramped, sharp but never hostile, and dark without collapsing into a flat black void.

## Design Language Summary

### What The UI Should Feel Like

- Precise
- Lightweight
- Calm
- Premium
- Mobile-first
- Structured like a field tool, not a social feed
- Emotional through contrast, not decoration

### What The UI Should Avoid

- rounded, bubbly mobile UI
- default Ionic-looking controls
- rainbow accent usage
- large soft cards everywhere
- overusing blur and glass
- full-screen solid black with no tonal separation
- body copy in mono everywhere
- too many nested containers
- decorative nature graphics that distract from function

## Visual DNA From The Inspiration Images

## 1. Structural Sharpness

Across the inspiration references, the strongest common trait is hard structure:

- black or near-black canvases
- white or muted hairline borders
- rectangular modules with minimal radius
- strong alignment and grid behavior
- clear separation between chrome and content

These interfaces feel authored because every panel looks intentional, not because they use many effects.

Implication for Sound Seed:

- use borders as the primary separator
- keep modules rectangular and crisp
- prefer framed sections over soft cards
- let spacing and typography create hierarchy before color does

## 2. Duo-Tone, Not Monotone

The inspirations do not rely on pure black alone.
They use carefully placed secondary tones:

- charcoal vs black
- deep green vs neutral field
- teal against white lines
- occasional orange or red as utility contrast

The important lesson is not “use many colors”.
The lesson is “use a limited second temperature to stop the interface from becoming dead”.

Implication for Sound Seed:

- treat green as the emotional accent
- support it with one cool partner tone such as teal/cyan for charts and instrumentation
- use warm tones only as utility states, not core brand language

## 3. Nature As Contrast, Not Theme Costume

The attached current-app-design and inspiration images show a useful tension:

- system-level UI is mechanical and grid-based
- backgrounds or image moments can be scenic, organic, or alive

This is the right direction for Sound Seed.
The app should not look “eco” in a literal way. It should feel like modern discovery software that occasionally opens a window into something lush.

Implication for Sound Seed:

- use scenic imagery in banners, map moments, or confirmation states
- use green gradients and mossy undertones sparingly
- avoid leaf patterns, fake wood textures, or overt botanical graphics

## 4. Monospaced Titles, Human Body Copy

The inspiration set uses mono type as a control-surface voice.
That works for titles, labels, status blocks, charts, tabs, and metadata.
It does not work well as the default body font for the whole product.

Implication for Sound Seed:

- headers and important titles: Geist Mono
- body copy, form text, descriptions, helper text: SF Pro
- mono should create identity and control
- sans should create legibility and warmth

## 5. Selective Containerization

The best references do not put every piece of content inside a card.
They alternate between open sections and framed sections.

Implication for Sound Seed:

- containerize decision-heavy modules
- leave some content open on the page to reduce visual heaviness
- use edge-to-edge imagery or open spacing to break up stacks of bordered panels

## What The Current Figma Screens Already Get Right

The current-app-design examples point toward the correct product identity.
The strongest patterns already visible there are:

- edge-to-edge dark layout with sharp framing
- hard rectangular segmented controls
- stacked module rhythm for seed detail and garden flows
- profile pages using strong imagery plus structured stats
- green used as action emphasis instead of background wallpaper
- confirmation states that feel bold and cinematic rather than cute

These should be preserved and formalized into reusable rules.

## Product-Specific Design Principles

## 1. The Map Is The Hero Surface

Tab 1 is not a feed.
It is a map-first discovery instrument.
Everything on top of the map should feel like overlay chrome.

Search, markers, modal triggers, and floating controls should look like control surfaces over terrain.

## 2. Music Artwork Is Treated As Raw Material

Album covers are already rich and colorful.
The UI around them should stay restrained so artwork provides contrast.

Use artwork as:

- marker payloads
- list anchors
- seed detail hero assets
- profile galleries

Do not compete with album art through noisy interface decoration.

## 3. Public Profiles Should Feel Authored, Not Form-Driven

The profile surface is a showcase, not a settings page.
It should emphasize:

- cover image
- avatar placement
- identity block
- stats as lightweight metadata
- album and seed galleries as cultural artifacts

## 4. Garden Should Feel Like A Time-Based Archive

Garden is not just another list page.
It is a logbook.

Its design should emphasize:

- temporal grouping
- map + archive duality
- hard segmented state changes
- density without chaos

## 5. Seed Detail Should Feel Like Inspecting A Found Object

Seed detail should feel deliberate and ritualistic.
The user is either:

- encountering a hidden nearby object
- inspecting a planted track
- deciding whether to collect

That means the page should feel precise, quiet, and high-contrast.

## Recommended Theme Direction

## Naming Direction

The current codebase uses the `ss` token namespace.
The new design language should introduce `meadow` as the future canonical namespace.

Recommended migration strategy:

- add `meadow` tokens first
- keep `ss` during transition
- migrate components gradually
- remove or alias old names later

## Recommended Tailwind Color Object

Use this as the target visual family under `theme.extend.colors.meadow`.

```js
meadow: {
  bg: '#0b0f0d',
  canvas: '#0e0c0c',
  panel: '#111312',
  panel2: '#151917',
  panel3: '#1b201d',
  line: '#262d29',
  lineStrong: '#36413b',
  text: '#f5f2eb',
  text2: '#c7c1b7',
  text3: '#7f7a73',
  lush: '#2E8B57',
  lushBright: '#00c996',
  moss: '#7fa876',
  teal: '#08c5c3',
  blue: '#5da9ff',
  ember: '#ff7a00',
  danger: '#e15b64'
}
```

### How To Use These Colors

- `bg` or `canvas`: app background field
- `panel`, `panel2`, `panel3`: tonal steps for modules and overlays
- `line`: default hairline border
- `lineStrong`: elevated border or active framing
- `lush` and `lushBright`: primary action gradient/accent
- `moss`: secondary organic accent
- `teal`: charts, activity, system feedback, highlight lines
- `ember`: utility or optional secondary emphasis only

## Recommended Gradient Direction

Primary brand gradient should stay close to the reference you provided.

Baseline:

- `from-[#2E8B57] to-[#00c996]`

Preferred refined family:

- `from-[#2d7f58] via-[#1ca870] to-[#00d39b]`

Use the gradient selectively on:

- key CTAs
- hidden seed label text
- confirmation emphasis
- progress or status accents

Do not use it as a general page background.

## Typography System

## Primary Font Roles

- Body, forms, helper text, paragraph copy: SF Pro Text / SF Pro Display
- Headers, section labels, action titles, tab labels, stats, metadata: Geist Mono

## Current Problem In Code

The current theme sets both `fontFamily.sans` and `fontFamily.mono` to Geist Mono.
This is too aggressive and makes the whole app feel more technical than usable.

## Recommended Font Mapping

```js
fontFamily: {
  sans: ['SF Pro Text', 'SF Pro Display', '-apple-system', 'BlinkMacSystemFont', 'Inter', 'sans-serif'],
  mono: ['Geist Mono Variable', 'Geist Mono', 'ui-monospace', 'SFMono-Regular', 'Menlo', 'monospace']
}
```

## Typographic Behavior

- page headers: mono, medium-to-bold, slightly tight leading
- section headers: mono, uppercase or title case depending on tone
- labels and badges: mono, small caps / uppercase tracking
- descriptions and bios: sans, normal tracking, higher readability
- numeric stats: mono for precision and consistency

## Shape, Spacing, And Borders

## Radius Strategy

Use less rounding than the current app.

Target scale:

- 0px for most structural panels
- 4px only where a sharp edge feels too severe
- 9999px only for intentional utility circles such as floating action icons

The current `6px` rounding is acceptable as a transition value, but the long-term direction should be flatter and more exact.

## Border Strategy

Borders matter more than shadows.

Rules:

- default: 1px hairline border
- active: stronger border or brighter foreground, not thicker borders everywhere
- use shadows sparingly and close to the object
- rely on tonal contrast first, shadow second

## Spacing Strategy

Mobile spacing should feel compact but breathable.

Recommended rhythm:

- 12px micro spacing
- 16px default internal spacing
- 20px to 24px module separation
- 32px to 40px for section breaks on major pages

The app should feel tight and deliberate, not airy in a generic luxury way.

## Motion Strategy

Motion should feel mechanical and controlled.

Use:

- 120ms to 180ms for taps, toggles, state changes
- 180ms to 240ms for overlays and list transitions
- 240ms to 320ms for modal emphasis or screen-level reveals

Avoid:

- bouncy springy motion on core navigation
- playful overshoot on major surfaces
- excessive scale animations

Good motion cues for Sound Seed:

- slight scale press on buttons
- subtle opacity and y-shift on panels
- shimmer or pulse only on load indicators and live states

## Surface Grammar

## Open vs Framed Content

Not everything should be boxed.

Use open layout for:

- hero map
- profile banner regions
- top-of-page identity moments
- major whitespace separators

Use framed modules for:

- form fields
- stats panels
- search results
- detail cards
- action docks
- grouped lists

## Image Treatment

Images should usually be:

- square or controlled aspect rectangles
- hard-edged or very lightly rounded
- bordered only when necessary
- allowed to provide the color burst in the interface

## Buttons And Controls

A strong control hierarchy is needed.

### Primary CTA

- rectangular
- high-contrast lush green fill or lush gradient
- black text/icons
- mono label

### Secondary Button

- dark panel background
- hairline border
- white or muted text
- no soft pill style

### Utility Icon Buttons

- circular or square only when acting like map/action tools
- minimal chrome
- used sparingly

### Toggles And Segments

- should not look like raw Ionic defaults
- should become strict framed controls
- active state should feel snapped, not glowy

## Current Codebase Audit

## Positive Foundations Already Present

The current codebase already contains several good foundations:

- `BaseHeader.vue` has a strong dot-matrix identity worth preserving
- `BaseModule.vue` already establishes bordered dark panels
- `BaseButton.vue` already centralizes some CTA behavior
- `DropSeedModal.vue`, `SeedInfoModal.vue`, and `ProfilePage.vue` are directionally aligned with the desired product tone
- `MapSeedMarker.vue` already uses the meadow-like green gradient for hidden seed state
- the garden segmented control already leans toward the hard-edged system style

These should be evolved, not discarded.

## Major Current Issues

### 1. Typography Is Backwards

The app currently uses mono as the default font almost everywhere.
This hurts warmth, readability, and product friendliness.

### 2. Accent Usage Is Too Inconsistent

There is a clear green accent, but also scattered blue, purple, amber, and generic light states that dilute the system.

The worst offender is `Tab3Page.vue`, which uses multiple arbitrary accent colors and generic dashboard card patterns that do not match the rest of the product.

### 3. Reusable Form Primitives Are Missing

Many pages still hand-roll inputs and buttons with copied utility classes.
This makes redesign expensive and inconsistent.

### 4. Containerization Is Too Uniform

Several pages stack bordered modules correctly, but too often every region gets boxed the same way.
The system needs more contrast between open and contained space.

### 5. Some Pages Still Feel Like Styled Ionic Instead Of A Product System

This is especially visible in:

- account controls
- auth/setup forms
- stats surfaces
- raw toggles and search inputs

## Page And Component Audit

## Tab 1: Explore

### Current Strengths

- map-first layout is correct
- search overlay is appropriately placed over terrain
- floating action controls are small and utilitarian
- visible seed markers using artwork is strong and product-specific

### Current Weaknesses

- floating buttons still look like Ionic fab buttons rather than brand chrome
- searchbar chrome is only partially systematized
- map overlay hierarchy could feel more instrument-like

### Direction

- keep the map visually dominant
- use compact overlay chrome with stronger meadow token discipline
- make map controls feel like precision tools, not app buttons

## Searchbar + Search Results

### Current Strengths

- result count/status chip is useful
- `BaseItemList.vue` already frames results well
- album art + metadata hierarchy is clear

### Current Weaknesses

- result rows still read like generic list cards
- system typography is too mono-heavy across all copy
- hover/active states are adequate but not yet distinctive

### Direction

- convert search into a more controlled panel language
- emphasize metadata precision through mono labels and sans body
- keep rows compact and artwork-driven

## Drop Seed Modal

### Current Strengths

- module stack is solid
- content hierarchy is understandable
- CTA placement is correct

### Current Weaknesses

- close button and CTA could feel more signature
- textarea shell is not yet a reusable field primitive
- typography is still too uniform

### Direction

- turn this into a reference layout for all creation flows
- pair strong mono headers with warm readable body and input text

## Seed Dropped Confirmation Overlay

### Current Strengths

- strong focused confirmation moment
- artwork-led center composition is correct
- bold confirmation title works well

### Current Weaknesses

- action stack can be richer and more systemized
- could use a more ceremonial visual rhythm
- should clearly reflect the “planted in the world” concept

### Direction

- preserve the centered cinematic confirmation
- use one strong bordered card plus two very distinct actions

## Seed Info Modal

### Current Strengths

- best-aligned surface in the app after profile
- sticky action dock is correct
- stacked details/stats/about/listen/location sequence is clear
- hidden state logic conceptually fits the product

### Current Weaknesses

- provider action buttons and panels can be more refined
- some sections feel equally weighted when they should not
- the dock needs a more branded control language

### Direction

- treat this as the canonical “inspect an object” screen
- let details, stats, and location read like field instrumentation
- listening links should feel like provider portals inside the system shell

## Garden

### Current Strengths

- map + archive structure is strong
- segmented control direction is right
- timeframe list already resembles a system log

### Current Weaknesses

- list rows are functional but generic
- hierarchy between page header, segment, map, and list could be more intentional
- the garden system should feel more archival and less like a standard list screen

### Direction

- preserve the archive metaphor
- make this feel like a chronological field journal
- use time labels and metadata more deliberately

## Stats Page

### Current Strengths

- data ambition is good
- charts and summaries are present

### Current Weaknesses

- visually the farthest page from the desired product language
- uses too many unrelated colors
- card style feels generic dashboard rather than Sound Seed
- donut and bar patterns need stronger brand discipline

### Direction

- redesign almost completely
- use meadow green + teal + neutral lines only
- reduce the number of competing card treatments
- make charts feel like monitoring instrumentation, not marketing widgets

## Profile Page

### Current Strengths

- strongest page in the codebase visually
- banner plus avatar offset works
- gallery strips are directionally correct
- activity graph is conceptually strong

### Current Weaknesses

- still slightly over-boxed
- body type needs SF Pro shift
- section rhythm can be tightened further
- some layout decisions should become reusable profile primitives

### Direction

- keep the art-led identity surface
- preserve asymmetry and top-heavy hero layout
- let galleries feel lighter, less boxed, and more editorial

## Profile Edit Page

### Current Strengths

- mirrors the public profile well
- has the right set of editable regions

### Current Weaknesses

- currently mixes form shell and preview shell without a formal base input system
- preview header is weaker than the public profile presentation
- upload actions feel utilitarian rather than fully integrated into the design system

### Direction

- formalize the editor as a control deck for the public profile surface
- split preview, identity, visuals, and albums into distinct reusable patterns

## Account Page

### Current Strengths

- information architecture is sensible
- grouped controls make sense

### Current Weaknesses

- raw Ionic toggle stands out too much
- many buttons and fields are page-local rather than tokenized
- this page still feels like settings, not product chrome

### Direction

- create base settings rows and a branded toggle
- make account pages feel consistent with the rest of the product system

## Auth And Setup Flow

### Current Strengths

- `AuthStageShell.vue` provides a strong shell concept
- progress segmentation is useful
- centered structured onboarding is correct

### Current Weaknesses

- field primitives are not abstracted
- glow/background treatment can be more refined and less generic
- pages still rely on repeated one-off input/button classes

### Direction

- onboarding should feel quiet, guided, and premium
- fields should become shared components immediately

## MapSeedMarker

### Current Strengths

- artwork-as-marker is correct
- hidden seed text marker is a good product-specific pattern
- the green gradient cue is already close to the right accent language

### Current Weaknesses

- visible artwork state is mostly raw image, which is good, but hidden state can be even more exact and brand-like
- marker scaling/bounce is slightly playful relative to the product tone

### Direction

- preserve art markers
- refine hidden marker to feel more like a precision map token
- reduce playful motion and keep feedback sharp

## Component Architecture Direction

The app should move toward a stronger atomic base system.

## Base Components To Preserve And Evolve

- `BaseButton`
- `BaseHeader`
- `BaseModule`

## Base Components To Add

- `BaseIconButton`
- `BaseInputText`
- `BaseInputTextarea`
- `BaseInputDropdown`
- `BaseInputCurrency`
- `BaseFieldShell`
- `BaseSegmentedControl`
- `BaseToggle`
- `BaseBadge`
- `BaseListRow`
- `BaseMediaRow`
- `BaseEmptyState`
- `BaseSurfaceHero`
- `BaseMetricStrip`
- `BaseActionDock`
- `BaseSearchInput`

## Rules For Base Components

- every input should share border, fill, focus, label, and helper behavior
- every CTA should come from base button primitives
- every segmented/toggle control should be tokenized
- repeated bordered shells should come from base modules or field shells, not page-local classes

## Implementation Priorities

## Phase 1: Theme And Typography

1. Add `meadow` colors to Tailwind.
2. Update font stacks so `sans` becomes SF Pro and `mono` remains Geist Mono.
3. Introduce CSS variables that match meadow naming or map existing `ss` tokens cleanly.
4. Reduce global radius.

## Phase 2: Primitive Components

1. expand `BaseButton`
2. create base input family
3. create base toggle and segmented control
4. create base icon button and badges
5. convert repeated surface classes into reusable shells

## Phase 3: Highest-Leverage Screens

1. search flow
2. seed detail flow
3. profile and profile editor
4. garden surfaces
5. stats redesign
6. auth/setup cleanup

## Phase 4: Polish

1. motion refinement
2. chart styling consistency
3. map chrome consistency
4. empty and loading state consistency

## Non-Negotiable Rules Going Forward

- do not use mono for all body text
- do not introduce random accent colors without a semantic role
- do not over-round structural surfaces
- do not wrap every section in the same card treatment
- do not ship raw Ionic-looking toggles/inputs if a base primitive should exist
- do not let green become a Spotify relic; it must become a meadow/lush product accent

## Working Design Sentence

If a future UI change does not feel like “a precise dark field tool with restrained lush accents for music discovery in real space”, it should be reconsidered.
