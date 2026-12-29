<script setup lang="ts">
import SeedWalk from "~/components/SeedWalk.vue";

/**
 * The quiet map behind the pricing sheet, with one walker picking up seeds.
 *
 * Plain SVG driven by one requestAnimationFrame loop: no video and no
 * animation library, because the whole scene is a dot moving along a
 * polyline and a few one-shot flourishes.
 *
 * Coordinates are drawn at 1:1 pixels on a 2000-wide canvas whose centre
 * (x = 1000) sits under the centre of the sheet. The canvas is not scaled to
 * the viewport, so the walk keeps its size and stays left of the sheet on any
 * desktop width; wider screens just reveal more map.
 */

const W = 2000;
const H = 1300;

// Streets on a regular grid. The walker only ever uses these lines, and the
// water sits in the lower right, far from the route, so the walk never
// crosses it.
const streetsX = Array.from({ length: 17 }, (_, i) => i * 120);
const streetsY = Array.from({ length: 8 }, (_, i) => 140 + i * 160);

// Closed loop on the left of the sheet (which spans x 720 to 1280).
const route: [number, number][] = [
  [600, 300],
  [600, 620],
  [600, 940],
  [480, 940],
  [480, 620],
  [360, 620],
  [360, 300],
];

// Deterministic buildings so server and client render the same map.
function rand(seed: number) {
  const x = Math.sin(seed * 9301 + 49297) * 233280;
  return x - Math.floor(x);
}
const buildings: { x: number; y: number; w: number; h: number }[] = [];
const parks: { x: number; y: number; w: number; h: number }[] = [];
streetsX.forEach((x, i) => {
  streetsY.forEach((y, j) => {
    const bx = x + 14;
    const by = y + 14;
    const bw = 92;
    const bh = 132;
    if ((i * 7 + j * 3) % 11 === 0) {
      parks.push({ x: bx, y: by, w: bw, h: bh });
      return;
    }
    const n = 2 + Math.floor(rand(i * 31 + j) * 3);
    for (let k = 0; k < n; k++) {
      const r1 = rand(i * 101 + j * 17 + k);
      const r2 = rand(i * 13 + j * 71 + k * 5);
      const w = 28 + Math.floor(r1 * 34);
      const h = 24 + Math.floor(r2 * 30);
      buildings.push({
        x: bx + Math.floor(rand(k + i + j * 3) * (bw - w)),
        y: by + (k * bh) / n + Math.floor(r2 * 6),
        w,
        h: Math.min(h, bh / n - 6),
      });
    }
  });
});

</script>

<template>
  <svg
    class="walk"
    :width="W"
    :height="H"
    :viewBox="`0 0 ${W} ${H}`"
    aria-hidden="true"
    focusable="false"
  >
    <defs>
      <!-- The veil keeps the map quiet under the sheet so the sheet leads. -->
      <radialGradient id="pw-veil" cx="1000" cy="560" r="760" gradientUnits="userSpaceOnUse">
        <stop offset="0" stop-color="#f2efe9" stop-opacity="0.9" />
        <stop offset="0.45" stop-color="#f2efe9" stop-opacity="0.55" />
        <stop offset="1" stop-color="#f2efe9" stop-opacity="0.1" />
      </radialGradient>
      <linearGradient id="pw-fade" x1="0" y1="0" x2="0" y2="1">
        <stop offset="0.75" stop-color="#f2efe9" stop-opacity="0" />
        <stop offset="1" stop-color="#f2efe9" stop-opacity="1" />
      </linearGradient>
    </defs>

    <rect :width="W" :height="H" fill="#f2efe9" />
    <!-- Faded as a whole so the map reads as setting, not content. -->
    <g opacity="0.7">
    <rect v-for="(p, i) in parks" :key="`p${i}`" :x="p.x" :y="p.y" :width="p.w" :height="p.h" rx="6" fill="#d3e8c6" />
    <rect
      v-for="(b, i) in buildings"
      :key="`b${i}`"
      :x="b.x"
      :y="b.y"
      :width="b.w"
      :height="b.h"
      rx="3"
      fill="#e6e1d7"
      stroke="#d6d0c4"
    />

    <g fill="none" stroke-linecap="square">
      <g stroke="#d9d3c7" stroke-width="18">
        <line v-for="x in streetsX" :key="`cx${x}`" :x1="x" :x2="x" y1="0" :y2="H" />
        <line v-for="y in streetsY" :key="`cy${y}`" :y1="y" :y2="y" x1="0" :x2="W" />
      </g>
      <g stroke="#ffffff" stroke-width="14">
        <line v-for="x in streetsX" :key="`sx${x}`" :x1="x" :x2="x" y1="0" :y2="H" />
        <line v-for="y in streetsY" :key="`sy${y}`" :y1="y" :y2="y" x1="0" :x2="W" />
      </g>
      <path d="M0 1080 L2000 520" stroke="#e8d69a" stroke-width="30" />
      <path d="M0 1080 L2000 520" stroke="#fde8a8" stroke-width="26" />
    </g>

    <path d="M1180 1300 C1300 1120 1480 1010 1640 900 S1900 700 2000 640 L2000 1300 Z" fill="#a9d0ee" />
    </g>

    <rect :width="W" :height="H" fill="url(#pw-veil)" />
    <rect :width="W" :height="H" fill="url(#pw-fade)" />

    <SeedWalk :route="route" :stops="[1, 3, 6]" />
  </svg>
</template>

<style scoped>
.walk {
  position: absolute;
  top: 0;
  left: 50%;
  transform: translateX(-50%);
  pointer-events: none;
  user-select: none;
}

/* On a phone the sheet fills the width, so the walk is scaled down and
   shifted so its top lap shows above the sheet and the rest runs behind it. */
@media (max-width: 760px) {
  .walk {
    left: 0;
    transform-origin: 0 0;
    transform: translate(-250px, -105px) scale(0.9);
  }
}
</style>
