<script setup lang="ts">
import type { Map as MapLibreMap } from "maplibre-gl";
import { GAME_RULES } from "~/data/demoWorld";
import { useDemoStore } from "~/stores/demo";
import type { DemoSeed } from "~/stores/demo";
import { demoMapStyle, type MapAppearance } from "~/utils/demoMapStyle";

/**
 * The map, and the walking.
 *
 * MapLibre draws the basemap; the reveal ring, your dot, the rustle and every
 * marker are Vue components in an overlay above it, positioned from
 * `map.project()` whenever the map moves. Markers stay ordinary reactive
 * components that way.
 *
 * **The basemap is OpenStreetMap through OpenFreeMap, in our own Apple Maps
 * style** (`utils/demoMapStyle.ts`): no key, no signup, light and dark. The
 * credit line is the licence's one requirement and stays visible.
 */

const props = defineProps<{ appearance: MapAppearance; selectedId?: string | null }>();
const emit = defineEmits<{
  select: [seed: DemoSeed];
  userMoved: [];
  /** Real load milestones for the loading screen, each sent once. */
  boot: [step: "style" | "tiles" | "seeds"];
}>();

const demo = useDemoStore();

/*
 * Zoom.
 *
 * The app's rules are 500 m to see a seed and 50 m to reveal and collect it,
 * a 10:1 ratio no phone screen holds at street zoom. The demo opens at about
 * 1.9 m per pixel, so the 50 m ring is ~26 px in radius, the 500 m band fills
 * the screen with mysteries, and the rustle of the seeds past it shows near
 * the edges. Real metres throughout: nothing is rescaled, so the compass and
 * the sheet tell the truth. Zoom in to walk the last few metres.
 */
const START_ZOOM = 14.5;
const MIN_ZOOM = 13;
const MAX_ZOOM = 18;

const container = ref<HTMLElement>();
let map: MapLibreMap | undefined;
let walkFrame = 0;
let resizeObserver: ResizeObserver | undefined;

/** Screen positions for everything the overlay draws, in container pixels. */
const points = ref<Record<string, { x: number; y: number }>>({});
const youPoint = ref({ x: 0, y: 0 });
/**
 * Ground metres per screen pixel at the current zoom.
 *
 * The two radius rings are distances on the ground, so the overlay draws them
 * from this rather than from a fixed pixel size. They were map layers at first
 * — a GeoJSON source whose worker never finished loading in either dev or
 * build, silently, with no error — and the overlay was already projecting the
 * same point anyway. Two divs beat a background thread that may not answer.
 */
const metresPerPixel = ref(1);
/** The live zoom, mirrored out of MapLibre so the app's chrome can grey out a
 *  zoom button that has nowhere left to go. Kept up to date by `project()`,
 *  which already runs on every `move`, and a zoom is a move. */
const zoom = ref(START_ZOOM);

function project() {
  if (!map) return;
  const next: Record<string, { x: number; y: number }> = {};
  for (const seed of demo.seeds) {
    const p = map.project([seed.lng, seed.lat]);
    next[seed.id] = { x: p.x, y: p.y };
  }
  points.value = next;
  for (const area of demo.rustleAreas) {
    const p = map.project([area.lng, area.lat]);
    next[`rustle:${area.id}`] = { x: p.x, y: p.y };
  }
  const me = map.project([demo.you.lng, demo.you.lat]);
  youPoint.value = { x: me.x, y: me.y };

  // MapLibre's zoom is defined against a 512px tile grid.
  const latitude = map.getCenter().lat;
  metresPerPixel.value =
    (40_075_016.686 * Math.cos((latitude * Math.PI) / 180)) /
    (512 * 2 ** map.getZoom());
  zoom.value = map.getZoom();
}

/**
 * Walk to a point instead of teleporting.
 *
 * The walk is the demo's whole argument — that you had to go there — so it has
 * to be visible. Real walking pace would be a minute of nothing, so this moves
 * at roughly a jog and caps the trip at 1.6s: long enough to read as travel,
 * short enough that nobody waits.
 */
function walkTo(lat: number, lng: number) {
  if (!map) return;
  cancelAnimationFrame(walkFrame);

  const from = { ...demo.you };
  const to = { lat, lng };
  const metres = Math.hypot(
    (to.lat - from.lat) * 111_320,
    (to.lng - from.lng) * 111_320 * Math.cos((from.lat * Math.PI) / 180),
  );
  if (metres < 0.5) return;

  const reduceMotion =
    window.matchMedia?.("(prefers-reduced-motion: reduce)").matches ?? false;
  const duration = reduceMotion ? 0 : Math.min(1600, Math.max(420, metres * 7));
  const started = performance.now();
  demo.isWalking = true;

  const step = (now: number) => {
    const t = duration === 0 ? 1 : Math.min(1, (now - started) / duration);
    // The app's `move` curve: strong ease-in-out for things crossing the screen.
    const eased = t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2;
    demo.moveTo(
      from.lat + (to.lat - from.lat) * eased,
      from.lng + (to.lng - from.lng) * eased,
    );
    project();
    if (t < 1) {
      walkFrame = requestAnimationFrame(step);
    } else {
      demo.isWalking = false;
      keepInView();
    }
  };
  walkFrame = requestAnimationFrame(step);
}

/** Pan only when you are close to leaving the screen — a map that recentres on
 *  every step takes the walking away from you. */
function keepInView() {
  if (!map) return;
  const size = map.getContainer().getBoundingClientRect();
  const me = map.project([demo.you.lng, demo.you.lat]);
  const margin = 72;
  const outside =
    me.x < margin ||
    me.y < margin + 40 ||
    me.x > size.width - margin ||
    me.y > size.height - margin - 120;
  if (outside) map.easeTo({ center: [demo.you.lng, demo.you.lat], duration: 500 });
}

/**
 * One step in or out, from the buttons.
 *
 * Zooms about the centre of the map rather than about you: you may have
 * dragged the map away to look at something, and pulling the view back to the
 * puck on a zoom would take that look away mid-gesture.
 */
function zoomBy(delta: number) {
  if (!map) return;
  map.easeTo({
    zoom: Math.min(MAX_ZOOM, Math.max(MIN_ZOOM, map.getZoom() + delta)),
    duration: 260,
  });
}

function centreOnYou() {
  if (!map) return;
  map.easeTo({
    center: [demo.you.lng, demo.you.lat],
    zoom: Math.max(map.getZoom(), START_ZOOM),
    duration: 450,
  });
}

onMounted(async () => {
  // v6 is ESM with named exports and no default export.
  const [{ Map: MapLibre, setWorkerUrl }, { default: workerUrl }] = await Promise.all([
    import("maplibre-gl"),
    // Bundled as a worker of its own: MapLibre otherwise looks for it (and the
    // chunk it imports) next to its own module, which Vite moves, and vector
    // tiles never draw.
    import("maplibre-gl/dist/maplibre-gl-worker.mjs?worker&url"),
  ]);
  setWorkerUrl(workerUrl);
  await import("maplibre-gl/dist/maplibre-gl.css");
  if (!container.value) return;

  map = new MapLibre({
    container: container.value,
    style: demoMapStyle(props.appearance),
    center: [demo.you.lng, demo.you.lat],
    zoom: START_ZOOM,
    minZoom: MIN_ZOOM,
    maxZoom: MAX_ZOOM,
    attributionControl: { compact: false },
    // The map is the whole window and nothing behind it scrolls, so a wheel
    // or trackpad zoom has nothing else it could mean.
    scrollZoom: true,
    // Off because a click is how you walk: the two clicks of a double-click
    // would send you somewhere before the zoom resolved.
    doubleClickZoom: false,
    dragRotate: false,
    pitchWithRotate: false,
    // Pinch to zoom, but never twist: the compass needle reads north as up.
    touchZoomRotate: true,
  });

  map.touchZoomRotate.disableRotation();
  map.on("error", (event) => console.warn("[demo map]", event.error?.message ?? event));

  map.once("style.load", () => emit("boot", "style"));
  map.on("load", () => {
    if (!map) return;
    project();
  });
  // The first idle is the first moment every visible tile has drawn. Seeds
  // count as ready only after that, once their markers have a projected
  // point, so the loading screen never lifts onto an empty map.
  map.once("idle", () => {
    emit("boot", "tiles");
    project();
    nextTick(() => {
      if (demo.seeds.length) emit("boot", "seeds");
      else watch(() => demo.seeds.length, () => nextTick(() => emit("boot", "seeds")), { once: true });
    });
  });

  map.on("move", project);
  map.on("dragstart", () => emit("userMoved"));
  map.on("click", (event) => walkTo(event.lngLat.lat, event.lngLat.lng));

  // The phone can change size (page resize, orientation): the map needs telling.
  resizeObserver = new ResizeObserver(() => {
    map?.resize();
    project();
  });
  resizeObserver.observe(container.value);

  // Planting adds a seed without moving the map, and markers only render once
  // they have a projected point — so a new seed needs a projection of its own.
  watch(() => demo.seeds.length, () => nextTick(project));
  // A hidden seed coming into the 500 m band (or leaving it) adds or removes
  // a rustle patch, which needs projecting too.
  watch(() => demo.rustleAreas.map((area) => area.id).join(), () => nextTick(project));
  watch(
    () => props.appearance,
    (next) => map?.setStyle(demoMapStyle(next), { diff: true }),
  );
});

onBeforeUnmount(() => {
  cancelAnimationFrame(walkFrame);
  resizeObserver?.disconnect();
  map?.remove();
  map = undefined;
});

/** Frame you and a seed together: the compass tap (`SeedCompass.framing`). */
function frame(seed: DemoSeed) {
  if (!map) return;
  map.fitBounds(
    [
      [Math.min(seed.lng, demo.you.lng), Math.min(seed.lat, demo.you.lat)],
      [Math.max(seed.lng, demo.you.lng), Math.max(seed.lat, demo.you.lat)],
    ],
    { padding: { top: 150, bottom: 190, left: 60, right: 60 }, maxZoom: 16.5, duration: 600 },
  );
}

defineExpose({ walkTo, centreOnYou, zoomBy, frame, zoom, minZoom: MIN_ZOOM, maxZoom: MAX_ZOOM });
</script>

<template>
  <div class="map-root">
    <div ref="container" class="map-canvas" />

    <div class="map-overlay">
      <DemoRustle
        v-for="area in demo.rustleAreas"
        :key="area.id"
        :point="points[`rustle:${area.id}`]"
        :radius="(area.radius * 0.6) / metresPerPixel"
        :index="area.index"
        :area-id="area.id"
      />

      <DemoMapYou
        :x="youPoint.x"
        :y="youPoint.y"
        :reveal-radius="GAME_RULES.revealRadius / metresPerPixel"
      />

      <template v-for="seed in demo.seeds" :key="seed.id">
        <DemoMapSeedMarker
          v-if="demo.visibility(seed) !== 'hidden'"
          :seed="seed"
          :point="points[seed.id]"
          :selected="seed.id === selectedId"
          @select="emit('select', seed)"
        />
      </template>
    </div>
  </div>
</template>

<style scoped>
.map-root {
  position: absolute;
  inset: 0;
  /* Contain the map's own stacking so it cannot sit on top of the app's
     chrome — the coach line, the controls and the tab bar. */
  z-index: 0;
  isolation: isolate;
}

.map-canvas {
  position: absolute;
  inset: 0;
  cursor: crosshair;
}

/* Markers sit above the map but must not swallow map clicks — each marker
   re-enables pointer events for itself. */
.map-overlay {
  position: absolute;
  inset: 0;
  pointer-events: none;
  z-index: 5;
}
</style>
