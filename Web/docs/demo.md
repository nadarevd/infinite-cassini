# Demo

### Why build this demo?
For product hunt. When users go on product hunt, there needs to be a clear and engaging demonstration of the product's capabilities. 

Sure, the app is not built for browser users; its an app for iOS users; However, we can explain the concept via a web-based demo that showcases the core features and user experience. We actually have a web version of the app sitting in the `infinite-cassini/Misc` directory; A ionic/capacitor project. We could take snippets of that app to build a self-contained, isolated simulation of a Meadow app experience in the browser. It uses MapBox, but it also uses an old Supabase instance, which I would not be using here. Since we're using nuxt, a pinia store could be a great way to create a backend simulation of the app's data and interactions. For example, displaying user profiles, posts, and interactions as if they were coming from a real backend, but actually being managed entirely within the pinia store. This approach allows us to create a convincing demo without relying on outdated or external backend services.

### What Can a user do in the Demo?
- Interact with the Mapbox instance
- Find seeds planted around the predetermined location
- Plant a seed
- Like a seed
- Comment on a seed

### Limitations of the Demo
- The ionic/capacitor project is built with an old design. We will need to implement it using liquid glass design principles to match the current look and feel of the Meadow app. I did install a vue liquid glass library in this landing page.
- The demo needs to be visually contained in an iPhone bezel container to give users a realistic sense of how the app would look and feel on an actual device.
- Some interactive features may be limited or simulated due to the lack of a real backend, meaning certain actions might not have persistent effects.
- The demo may not fully capture the performance and responsiveness of the actual Meadow app on iOS devices.

### Considerations
- Build the app in a modular fashion. For example, a BaseTable component is build with a BaseTableTools, BaseTableHeaders, and BaseTableRows components, allowing for easier maintenance and reusability across different parts of the demo. We chain the specific child components by name, to the point where we have components like BaseTableToolsFilterButtons.vue.
- You do not need to build this using ionic/capacitor at all. Use the old app to extract the necessary logic/concepts, and then implement them using modern Vue and Nuxt practices to create a seamless and maintainable web-based demo.
- Consider using mock data and local state management to simulate backend interactions, ensuring that the demo remains fully functional without relying on external services.

### End Goal
You need to pretend to be a viscious, honest critic of the demo, providing candid feedback on its strengths and weaknesses, and suggesting improvements to make it more engaging and realistic for users. Focus on aspects such as user interface design, interactivity, performance, and overall user experience.

### Key Points to Evaluate
- Visual fidelity: How closely does the demo match the intended design of the Meadow app?
- Interactivity: Are all interactive elements functional and intuitive?
- Performance: Does the demo respond quickly and smoothly to user actions?
- Realism: Does the demo provide a convincing representation of the actual app experience?
- Maintainability: Is the code modular, well-structured, and easy to extend or modify?

You need to be able to answer "Hell yes!" to the following questions:
- Would i use this iOS app?
- Would i recommend this iOS app to others?
- Would i find this iOS app enjoyable and engaging to use?
- Would I pay for this iOS app?
- Would I continue using this iOS app over time?
- Would I feel confident recommending this iOS app to friends and family?
- Would I feel that this iOS app provides good value for the time and money invested?

---

## Built — 12 September 2026

The demo is live at `/demo`. What exists, and the calls made along the way.

### Shape

```
app/pages/demo.vue              page frame: pitch, four steps, CTA, the phone
app/components/demo/
  DemoPhone.vue                 the bezel; sets the 390×844 stage
  DemoStatusBar.vue             iOS status bar, real clock
  DemoApp.vue                   screens, sheets, and the coach line
  DemoMap.vue                   Leaflet, radius rings, the walk animation
  DemoMapSeedMarker.vue         resolved / unresolved seed
  DemoMapYou.vue                the "you are here" puck
  DemoTabBar.vue                floating Liquid Glass tab bar
  DemoSheet.vue                 the sheet every modal is built on
  DemoSeedSheet.vue             + Header / Stats / Actions / Comments
  DemoPlantSheet.vue            + Search
  DemoGarden.vue                picked up / placed by you
  DemoCoach.vue, DemoToast.vue, DemoAvatar.vue
app/stores/demo.ts              the fake backend: seeds, reach, likes, comments
app/data/demoWorld.ts           catalogue, people, the seven planted seeds
app/assets/css/demo.css         the app's dark palette + the glass treatment
```

Components are named in full and chained by role, per the convention in
"Considerations" — `nuxt.config.ts` sets `pathPrefix: false` on the folder so
the filename *is* the component name.

### Decisions worth arguing with

**MapLibre + OpenFreeMap, in our own Apple Maps style.** The basemap is
OpenStreetMap data from OpenFreeMap's vector tiles (no key, no signup,
commercial use allowed, attribution required and shown), drawn by the style in
`utils/demoMapStyle.ts`: warm ground, white roads, beige blocks, green parks and
uppercase grey street names in light; slate blue with teal parks in dark,
matching the app's MapKit screenshots. Apple's own tiles are not an option on
the web without MapKit JS, which needs a paid developer account's signed token.

**MapLibre's worker is bundled and pointed at explicitly** (`?worker&url`, `setWorkerUrl`). It looks
for its worker next to its own module, which Vite moves; without it the worker
never starts and nothing vector ever draws (this is what made the old GeoJSON
rings "silently never load").

Two tile sources were tried and rejected: CARTO's dark basemap now stamps
"API KEY REQUIRED" across every tile, and OpenStreetMap's own tiles returned
`403 Access blocked — app is not following the tile usage policy`, which is a
launch-day outage waiting to happen on a page that might get real traffic.

**The radius rings are DOM, not map layers.** They started as a GeoJSON source
with two circle layers. The source never finished loading — `isSourceLoaded()`
stayed false forever, in dev and in the build, with no error event — because
MapLibre parses GeoJSON in a worker that never answered. The overlay was
already projecting the same point for markers, so the rings are two divs sized
from metres-per-pixel at the current zoom. No worker, no handshake.

**The SwiftUI app is the design reference, not the Ionic one.** The
`ui-examples/current-app-design` screenshots are the *old* black-and-mono look.
`Meadow/Design/DesignSystem.swift` is what the app looks like now, and every
colour in `demo.css` is the dark value of one of its semantic tokens.

**Liquid Glass: `BaseLiquidGlass.vue`, shared by the site.**
`@wxperia/liquid-glass-vue` refracts what is behind an element through an SVG
displacement map, which CSS cannot do. One wrapper serves the demo's sheets and
tab bar *and* the site header (`over-light` + a white `tint` for the light
site), and works around three things:

1. **It builds the displacement map at `glassSize`, default 270×69, and the
   filter region is that map.** On anything bigger only a corner frosts — which
   is exactly the sliver that showed at the top-left of the sheets. It now
   measures its host with a `ResizeObserver` and feeds the real size back.
2. It reads `window.navigator` during setup, so it cannot be server rendered:
   `<ClientOnly>`, with the CSS treatment as the fallback.
3. Its inner element is hardcoded `display: inline-flex; align-items: center`
   with its own padding, and nothing in its chain lets a child shrink — it was
   written for pill buttons.

Toasts and the coach line stay on `.m-glass`: they are small, they move, and a
displacement filter on each costs more than it shows. The pane clips its own
contents, so anything that hangs outside it — the header's mobile drawer —
lives beside the glass, not inside it.

**Rules are mirrored, not reinvented.** `GameRules` and `MysteryFunnel`: a
mystery "?" within 500 m (hidden again only past 550 m), revealed for good and
collectable within 50 m (one blue ring), the rustle beyond 500 m, the compass
pointing at the nearest seed you could still collect; growth by
pickup count, ten free plants a week, seven-day lifetime, and the settled-vs-
unsettled `SeedReach` distinction all come from the Swift source. The store is
the only place they are written down.

**The walk is the product.** Tapping the map walks you there over up to 1.6s;
a mystery flips to its album art as it enters the 50 m ring and stays
revealed, as `applyFunnel` in the store does. The map opens at ~2.4 m per
pixel so all three bands (ring, mysteries, rustle) fit on one screen.

### Watch out for

**The glass package swallows height constraints.** It nests a wrapper of its
own between `.glass` and your content, and nothing in that chain lets a child
shrink — so a sheet taller than the screen gets clipped by `.glass`'s
`overflow: hidden` and never scrolls. `DemoGlass.vue` forces `min-height: 0`
and `flex: 1` through every link. Any new scrolling content inside glass
depends on that.

**Third-party CSS loads after yours.** Both Leaflet's and MapLibre's
stylesheets are imported at runtime, so they win every specificity tie —
attribution padding and colours silently computed to their values, not ours,
until the selectors were lengthened to match the control's own container.

**Class names collide with Tailwind.** A scoped style does not stop Tailwind's
own utilities from matching the same element. `.ring` on the play button's
progress circle picked up Tailwind's `ring` utility and painted a green box
around the button. Renamed to `.progress-ring`. Anything named after a bare
utility — `ring`, `border`, `shadow`, `blur`, `grid`, `table`, `container` —
will do the same.

### Still open

1. **Audio.** Previews are silent. The in-app label saying so has been
   removed at your request; the page's own disclaimer still states it, so the
   demo is not claiming sound it does not have. `DemoTrack.previewUrl` is the
   seam — fill it and `DemoSeedSheetHeader` plays for real. Needs a rights
   answer first.
2. **No favicon anywhere on the site.** Unrelated to the demo, visible on every
   tab a Product Hunt visitor opens.
3. **Real geolocation** as an opt-in toggle, for people who actually are
   outside.
4. **A share card** — "here's my garden" is the obvious viral surface and the
   demo does not have one.
