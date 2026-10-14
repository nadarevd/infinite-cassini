<script setup lang="ts">
import type { MarkerSkin } from "~/data/demoWorld";
import { useDemoStore } from "~/stores/demo";
import { distanceLabel, type DemoSeed } from "~/stores/demo";

/**
 * A seed on the map: the app's `SeedMarkerView`, drawn from the Figma marker
 * component (`Meadow/Markers`, 383:138).
 *
 * The chassis, edge and decoration are the design's own SVG exports in
 * `public/demo/markers`, laid out in the marker's 48 × 66 box exactly as the
 * component places them. The face is the seed's artwork once revealed, or the
 * vector mystery face (`Map/Mystery Face`, 485:3277) while it is a mystery.
 *
 * - Anchor: the terminal centre (24, 62) sits on the seed's coordinate.
 * - Selected: 48 → 56 pt about the anchor (`MarkerGeometry.selectedScale`).
 * - Reveal (07d): gathers to 0.94 while the "?" face turns edge-on, then the
 *   artwork turns in as the marker rises to 1.04 and settles.
 * - Collected: the body fades to 0.5.
 */
const props = defineProps<{
  seed: DemoSeed;
  point?: { x: number; y: number };
  selected?: boolean;
}>();

const emit = defineEmits<{ select: [] }>();

const demo = useDemoStore();

interface SkinArt {
  /** File stem in `public/demo/markers`. */
  file: string;
  /** Chassis export, with its drop-shadow overhang. */
  chassis: { w: number; h: number; x: number; y: number };
  hairline?: boolean;
  specular?: boolean;
  /** Frosted glass blurs the map behind its silhouette. */
  frosted?: boolean;
  decoration?: { w: number; h: number; x: number };
}

const WIDE = { w: 68, h: 86, x: -10, y: -6 };
const SKINS: Record<MarkerSkin, SkinArt> = {
  matte: { file: "matte", chassis: WIDE, hairline: true },
  glossy: { file: "glossy", chassis: WIDE, specular: true },
  "metallic-gold": { file: "gold", chassis: WIDE, specular: true },
  "frosted-glass": {
    file: "frosted",
    chassis: { w: 60, h: 78, x: -6, y: -4 },
    hairline: true,
    specular: true,
    frosted: true,
  },
  "cherry-blossom": {
    file: "cherry",
    chassis: WIDE,
    specular: true,
    decoration: { w: 53.68, h: 66, x: -5.68 },
  },
};

/** The marker silhouette, from the hairline export (49 × 67 box). */
const SILHOUETTE =
  "M24.501 0.25C34.696 0.25 43.802 6.626 47.289 16.206C50.721 25.636 47.987 36.189 40.451 42.767L40.089 43.076C38.643 44.29 37.077 45.407 35.548 46.465C34.015 47.525 32.524 48.524 31.21 49.514C29.896 50.504 28.776 51.473 27.986 52.465C27.198 53.455 26.751 54.451 26.751 55.5C26.751 56.319 26.712 57.086 26.793 57.785C26.874 58.476 27.069 59.054 27.508 59.493C29.115 61.103 29.165 63.678 27.656 65.347L27.506 65.505C25.846 67.166 23.156 67.166 21.496 65.505C19.836 63.845 19.836 61.155 21.496 59.495L21.649 59.324C21.981 58.909 22.139 58.39 22.209 57.785C22.29 57.085 22.251 56.319 22.251 55.5C22.251 54.451 21.804 53.455 21.016 52.465C20.226 51.473 19.106 50.504 17.792 49.514C16.479 48.524 14.987 47.525 13.455 46.465C11.926 45.407 10.36 44.29 8.914 43.076C1.104 36.524 -1.773 25.786 1.713 16.206C5.2 6.626 14.306 0.25 24.501 0.25Z";

const art = computed(() => SKINS[demo.person(props.seed.planterId).skin]);
const src = (part: string) => `/demo/markers/${art.value.file}-${part}.svg`;

const visibility = computed(() => demo.visibility(props.seed));
const isMystery = computed(() => visibility.value === "mystery");
const collected = computed(() => props.seed.isCollectedByMe);
const metres = computed(() => demo.distanceTo(props.seed));
const artwork = computed(() => `/images/${demo.track(props.seed.trackId).art}.webp`);

/* The reveal plays once, when this seed crosses the ring while on screen. */
const turning = ref(false);
let turnTimer: ReturnType<typeof setTimeout> | undefined;
watch(isMystery, (now, before) => {
  if (before && !now && demo.justRevealed.has(props.seed.id)) {
    turning.value = true;
    clearTimeout(turnTimer);
    turnTimer = setTimeout(() => (turning.value = false), 900);
  }
});
onBeforeUnmount(() => clearTimeout(turnTimer));

const label = computed(() => {
  const away = distanceLabel(metres.value);
  if (isMystery.value) return `Something's planted here. Get closer to see what. ${away} away.`;
  const track = demo.track(props.seed.trackId);
  return `${track.title} by ${track.artist}${collected.value ? ". Collected" : ""}. ${away} away.`;
});
</script>

<template>
  <button
    v-if="point"
    class="marker"
    :class="{ selected, turning, collected }"
    :style="{ left: `${point.x}px`, top: `${point.y}px`, zIndex: selected ? 3 : isMystery ? 1 : 2 }"
    :aria-label="label"
    :aria-pressed="selected ? 'true' : 'false'"
    @click.stop="emit('select')"
  >
    <span class="box">
      <span class="body">
        <span
          v-if="art.frosted"
          class="frost"
          :style="{ clipPath: `path('${SILHOUETTE}')` }"
          aria-hidden="true"
        />
        <img
          class="layer"
          :src="src('chassis')"
          alt=""
          :width="art.chassis.w"
          :height="art.chassis.h"
          :style="{ left: `${art.chassis.x}px`, top: `${art.chassis.y}px` }"
        />
        <img
          v-if="art.hairline"
          class="layer"
          :src="src('hairline')"
          alt=""
          width="49"
          height="67"
          style="left: -0.5px; top: -0.5px"
        />
        <img
          v-if="art.specular"
          class="layer"
          :src="src('specular')"
          alt=""
          width="48"
          height="66"
          style="left: 0; top: 0"
        />

        <span class="face">
          <img v-if="!isMystery" class="artwork" :src="artwork" alt="" width="40" height="40" loading="lazy" />
          <svg
            v-if="isMystery || turning"
            class="mystery"
            viewBox="0 0 40 40"
            width="40"
            height="40"
            aria-hidden="true"
          >
            <rect width="40" height="40" rx="20" fill="var(--m-soil)" />
            <circle cx="9.1" cy="27.1" r="1.1" fill="var(--m-soil-hi)" />
            <circle cx="29.8" cy="9.8" r="0.8" fill="var(--m-soil-hi)" />
            <circle cx="31.7" cy="29.2" r="1.2" fill="var(--m-soil-hi)" />
            <circle cx="11.7" cy="11.7" r="0.7" fill="var(--m-soil-hi)" />
            <path
              d="M14.5 15C14.5 11.6 17 9.2 20.2 9.2C23.4 9.2 25.8 11.5 25.8 14.5C25.8 17.2 24 18.5 22.3 19.7C20.9 20.7 20.2 21.8 20.2 23.5V24.6"
              stroke="var(--m-mystery-glyph)"
              stroke-width="3.4"
              stroke-linecap="round"
              stroke-linejoin="round"
              fill="none"
            />
            <path
              d="M20.2 27.6C21.9 29.1 22.5 30.2 22.5 31.2C22.5 32.5 21.5 33.5 20.2 33.5C18.9 33.5 17.9 32.5 17.9 31.2C17.9 30.2 18.5 29.1 20.2 27.6Z"
              fill="var(--m-mystery-glyph)"
            />
          </svg>
        </span>

        <img
          v-if="art.decoration"
          class="layer"
          :src="src('deco')"
          alt=""
          :width="art.decoration.w"
          :height="art.decoration.h"
          :style="{ left: `${art.decoration.x}px`, top: 0 }"
        />
      </span>
    </span>
  </button>
</template>

<style scoped>
/* The button is the 48 × 66 box, pulled up and left so (24, 62) is the point. */
.marker {
  position: absolute;
  width: 48px;
  height: 66px;
  margin: -62px 0 0 -24px;
  padding: 0;
  border: 0;
  background: none;
  pointer-events: auto;
  cursor: pointer;
  -webkit-tap-highlight-color: transparent;
}

.marker:focus-visible {
  outline: none;
}

.marker:focus-visible .box {
  outline: 2px solid #0a84ff;
  outline-offset: 2px;
  border-radius: 26px 26px 26px 26px;
}

.box {
  position: absolute;
  inset: 0;
  transform-origin: 24px 62px;
  transition: transform 320ms cubic-bezier(0.34, 1.4, 0.64, 1);
}

.selected .box {
  transform: scale(1.1667);
}

.marker:active .box {
  transform: scale(0.96);
}

.selected:active .box {
  transform: scale(1.12);
}

.body {
  position: absolute;
  inset: 0;
  transition: opacity 350ms ease-in-out 150ms;
}

.collected .body {
  opacity: 0.5;
}

.layer {
  position: absolute;
  max-width: none;
  pointer-events: none;
}

.frost {
  position: absolute;
  left: -0.5px;
  top: -0.5px;
  width: 49px;
  height: 67px;
  backdrop-filter: blur(6px) saturate(140%);
  -webkit-backdrop-filter: blur(6px) saturate(140%);
}

/* Artwork: the 40 pt circle at inset 4. */
.face {
  position: absolute;
  left: 4px;
  top: 4px;
  width: 40px;
  height: 40px;
  border-radius: 50%;
  overflow: hidden;
  perspective: 120px;
}

.artwork,
.mystery {
  position: absolute;
  inset: 0;
  width: 40px;
  height: 40px;
  border-radius: 50%;
  object-fit: cover;
}

/* The reveal (07d). */
.turning .box {
  animation: gather 760ms linear;
}

.turning .mystery {
  animation: turn-away 200ms cubic-bezier(0.42, 0, 1, 1) forwards;
}

.turning .artwork {
  animation: turn-in 560ms cubic-bezier(0.34, 1.5, 0.64, 1) 200ms both;
}

@keyframes gather {
  0% {
    transform: scale(1);
  }
  13% {
    transform: scale(0.94);
  }
  26% {
    transform: scale(0.96);
  }
  55% {
    transform: scale(1.04);
  }
  100% {
    transform: scale(1);
  }
}

@keyframes turn-away {
  0%,
  50% {
    transform: scaleX(1);
  }
  100% {
    transform: scaleX(0);
  }
}

@keyframes turn-in {
  from {
    transform: scaleX(0);
  }
  to {
    transform: scaleX(1);
  }
}

/* Reduce Motion: the faces cross-fade, nothing turns or bounces. */
@media (prefers-reduced-motion: reduce) {
  .box {
    transition: none;
  }

  .turning .box,
  .turning .artwork {
    animation: none;
  }

  .turning .mystery {
    animation: fade-out 200ms ease-in-out forwards;
  }
}

@keyframes fade-out {
  to {
    opacity: 0;
  }
}
</style>
