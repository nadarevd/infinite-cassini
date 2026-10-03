<script setup lang="ts">
import type { Map as MapLibreMap, StyleSpecification } from "maplibre-gl";
import { DEMO_CENTRE, GAME_RULES } from "~/data/demoWorld";
import { useDemoStore } from "~/stores/demo";
import type { DemoSeed } from "~/stores/demo";

/**
 * The map, and the walking.
 *
 * MapLibre draws the basemap and the two radius circles; every marker is a Vue
 * component in an overlay above it, positioned from `map.project()` whenever
 * the map moves. Markers stay ordinary reactive components that way — no
 * rendering Vue into detached DOM nodes and re-rendering them by hand, which is
 * what the old Ionic app had to do with Mapbox.
 *
 * **The basemap is MapTiler's `streets-v4-dark`, with its labels and footpaths
 * removed.** Street names and pedestrian trails are noise here: the demo is
 * about one park and two radii, and a map covered in type competes with the
 * seeds for attention. They can only be removed from *vector* tiles — a raster
 * tile has the type burned into the image — which is why this is MapLibre and
 * not Leaflet.
 *
 * MapTiler needs a key (`NUXT_PUBLIC_MAPTILER_KEY`). Without one the map falls
 * back to Esri's Dark Gray Canvas raster, which is dark and nearly label-free,
 * so a checkout with no environment still gets a working demo.
 */

const emit = defineEmits<{ select: [seed: DemoSeed] }>();

const demo = useDemoStore();
const config = useRuntimeConfig();

const START_ZOOM = 15.4;
/*
 * Zoom range.
 *
 * The floor is where the 150 m discovery ring is still bigger than the puck
 * drawn at its centre; the ceiling is where the basemap's own tiles run out
 * and MapLibre starts upscaling. Both radius rings are drawn from
 * `metresPerPixel`, so they follow the zoom for free.
 */
const MIN_ZOOM = 13.5;
const MAX_ZOOM = 18.5;

/** Label layers, and the footpath layers that clutter a park at this zoom. */
const DROP_LAYER = /label|place|poi|housenumber|path|pedestrian|footway|track|cycle/i;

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

/** Esri's dark canvas: no key, no signup, and dark out of the box. */
const fallbackStyle: StyleSpecification = {
  version: 8,
  sources: {
    esri: {
      type: "raster",
      tiles: [
        "https://services.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Dark_Gray_Base/MapServer/tile/{z}/{y}/{x}",
      ],
      tileSize: 256,
      attribution: "© Esri, HERE, Garmin, © OpenStreetMap contributors",
    },
  },
  layers: [{ id: "esri", type: "raster", source: "esri" }],
};

function project() {
  if (!map) return;
  const next: Record<string, { x: number; y: number }> = {};
  for (const seed of demo.seeds) {
    const p = map.project([seed.lng, seed.lat]);
    next[seed.id] = { x: p.x, y: p.y };
  }
  points.value = next;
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

/** Strip the type and the footpaths out of a vector style. */
function simplify(instance: MapLibreMap) {
  for (const layer of instance.getStyle().layers ?? []) {
    if (layer.type === "symbol" || DROP_LAYER.test(layer.id)) {
      instance.removeLayer(layer.id);
    }
  }
}

onMounted(async () => {
  // v6 is ESM with named exports and no default export.
  const { Map: MapLibre } = await import("maplibre-gl");
  await import("maplibre-gl/dist/maplibre-gl.css");
  if (!container.value) return;

  const key = config.public.maptilerKey;
  const usingVector = Boolean(key);

  map = new MapLibre({
    container: container.value,
    style: usingVector
      ? `https://api.maptiler.com/maps/streets-v4-dark/style.json?key=${key}`
      : fallbackStyle,
    center: [demo.you.lng, demo.you.lat],
    zoom: START_ZOOM,
    minZoom: MIN_ZOOM,
    maxZoom: MAX_ZOOM,
    attributionControl: { compact: false },
    // The phone is the viewport: a wheel over the map should scroll the page,
    // not zoom it. The buttons and pinch are the way in. See `zoomBy`.
    scrollZoom: false,
    // Off because a click is how you walk: the two clicks of a double-click
    // would send you somewhere before the zoom resolved.
    doubleClickZoom: false,
    dragRotate: false,
    pitchWithRotate: false,
    // Pinch to zoom, but never twist: a rotated map would leave the compass-
    // less markers and the radius key pointing the wrong way.
    touchZoomRotate: true,
  });

  map.touchZoomRotate.disableRotation();

  map.on("load", () => {
    if (!map) return;
    if (usingVector) simplify(map);
    project();
  });

  map.on("move", project);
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
});

onBeforeUnmount(() => {
  cancelAnimationFrame(walkFrame);
  resizeObserver?.disconnect();
  map?.remove();
  map = undefined;
});

defineExpose({ walkTo, centreOnYou, zoomBy, zoom, minZoom: MIN_ZOOM, maxZoom: MAX_ZOOM });
</script>

<template>
  <div class="map-root">
    <div ref="container" class="map-canvas" />

    <div class="map-overlay">
      <DemoMapYou
        :x="youPoint.x"
        :y="youPoint.y"
        :discovery-radius="GAME_RULES.discoveryRadius / metresPerPixel"
        :reveal-radius="GAME_RULES.revealRadius / metresPerPixel"
        :collect-radius="GAME_RULES.collectRadius / metresPerPixel"
      />

      <DemoMapSeedMarker
        v-for="seed in demo.seeds"
        :key="seed.id"
        :seed="seed"
        :point="points[seed.id]"
        @select="emit('select', seed)"
      />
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
