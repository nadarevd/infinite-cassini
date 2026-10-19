<script setup lang="ts">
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
  [600, 940],
  [480, 940],
  [480, 620],
  [360, 620],
  [360, 300],
];
const routeD = `M${route.map((p) => p.join(" ")).join(" L")} Z`;

const segments = route.map((a, i) => {
  const b = route[(i + 1) % route.length]!;
  return { a, b, len: Math.hypot(b[0] - a[0], b[1] - a[1]) };
});
const LOOP = segments.reduce((s, g) => s + g.len, 0);

function pointAt(d: number): [number, number] {
  let rest = ((d % LOOP) + LOOP) % LOOP;
  for (const s of segments) {
    if (rest <= s.len) {
      const t = rest / s.len;
      return [s.a[0] + (s.b[0] - s.a[0]) * t, s.a[1] + (s.b[1] - s.a[1]) * t];
    }
    rest -= s.len;
  }
  return route[0]!;
}

function distanceTo(p: [number, number]): number {
  let d = 0;
  for (const s of segments) {
    const onX = s.a[0] === s.b[0] && p[0] === s.a[0];
    const onY = s.a[1] === s.b[1] && p[1] === s.a[1];
    if (onX || onY) {
      const along = Math.hypot(p[0] - s.a[0], p[1] - s.a[1]);
      if (along <= s.len) return d + along;
    }
    d += s.len;
  }
  return 0;
}

// Three seeds on street corners of the route, using the app's own marker art.
const seeds = [
  { at: [600, 620] as [number, number], src: "/images/app/markers/marker-cherry-sm.webp", w: 133, h: 166 },
  { at: [480, 940] as [number, number], src: "/images/app/markers/marker-eldertree-sm.webp", w: 141, h: 178 },
  { at: [360, 300] as [number, number], src: "/images/app/markers/marker-sparkle-sm.webp", w: 124, h: 161 },
].map((s) => ({ ...s, d: distanceTo(s.at), dw: s.w * 0.42, dh: s.h * 0.42 }));

const EMOJI = ["🤩", "😎", "🥹", "🫨", "🕺", "🎧"];
const PERIOD_MS = 12000;
const TRAIL = 520;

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

const walker = ref<SVGGElement>();
const ring = ref<SVGCircleElement>();
const trail = ref<SVGPathElement>();
const bubble = ref<SVGGElement>();
const emoji = ref("🤩");
const seedEls = ref<SVGGElement[]>([]);
const plusEls = ref<SVGTextElement[]>([]);

// Still frame for reduced motion and for the server render: the walker has
// just reached the first seed, with the bubble up.
const still = pointAt(seeds[0]!.d - 4);
const pos = ref<[number, number]>(still);
const trailOffset = ref(TRAIL - (seeds[0]!.d - 4));

let raf = 0;
let elapsed = 0;
let last = 0;
let pickups = 0;

function pickup(i: number) {
  const seed = seedEls.value[i];
  const plus = plusEls.value[i];
  emoji.value = EMOJI[pickups % EMOJI.length]!;
  pickups++;
  ring.value?.animate(
    [{ fillOpacity: 0.14 }, { fillOpacity: 0.32 }, { fillOpacity: 0.14 }],
    { duration: 600, easing: "ease-out" },
  );
  // The seed lifts and fades, then grows back while the walker is elsewhere,
  // so every lap starts with all three seeds on the map.
  seed?.animate(
    [
      { transform: "translateY(0)", opacity: 1 },
      { transform: "translateY(-14px)", opacity: 0, offset: 0.06 },
      { transform: "translateY(0)", opacity: 0, offset: 0.8 },
      { transform: "translateY(0)", opacity: 1 },
    ],
    { duration: 6000, easing: "ease-out" },
  );
  plus?.animate(
    [
      { transform: "translateY(0)", opacity: 1 },
      { transform: "translateY(-24px)", opacity: 0 },
    ],
    { duration: 600, easing: "ease-out" },
  );
  bubble.value?.animate(
    [
      { transform: "scale(0.6)", opacity: 0 },
      { transform: "scale(1.06)", opacity: 1, offset: 0.1 },
      { transform: "scale(1)", opacity: 1, offset: 0.16 },
      { transform: "scale(1)", opacity: 1, offset: 0.84 },
      { transform: "scale(1)", opacity: 0 },
    ],
    { duration: 1800, easing: "ease-out" },
  );
}

function frame(now: number) {
  // Clamp the step so a backgrounded tab does not jump the walker forward.
  const dt = Math.min(now - last, 100);
  last = now;
  const prev = (elapsed / PERIOD_MS) * LOOP;
  elapsed = (elapsed + dt) % PERIOD_MS;
  const d = (elapsed / PERIOD_MS) * LOOP;
  seeds.forEach((s, i) => {
    const crossed = prev <= d ? prev < s.d && d >= s.d : prev < s.d || d >= s.d;
    if (crossed) pickup(i);
  });
  pos.value = pointAt(d);
  trailOffset.value = (((TRAIL - d) % LOOP) + LOOP) % LOOP;
  raf = requestAnimationFrame(frame);
}

function start() {
  cancelAnimationFrame(raf);
  last = performance.now();
  raf = requestAnimationFrame(frame);
}

function onVisibility() {
  if (document.hidden) cancelAnimationFrame(raf);
  else start();
}

let reduce: MediaQueryList | undefined;
function onMotionChange() {
  if (reduce?.matches) {
    cancelAnimationFrame(raf);
    pos.value = still;
    trailOffset.value = TRAIL - (seeds[0]!.d - 4);
  } else start();
}

onMounted(() => {
  reduce = window.matchMedia("(prefers-reduced-motion: reduce)");
  reduce.addEventListener("change", onMotionChange);
  document.addEventListener("visibilitychange", onVisibility);
  if (!reduce.matches) {
    elapsed = 0;
    start();
  }
});

onBeforeUnmount(() => {
  cancelAnimationFrame(raf);
  reduce?.removeEventListener("change", onMotionChange);
  document.removeEventListener("visibilitychange", onVisibility);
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

    <!-- Ahead of the walker the route is dotted; behind it, solid. -->
    <path :d="routeD" fill="none" stroke="#007aff" stroke-opacity="0.45" stroke-width="4" stroke-dasharray="0.1 12" stroke-linecap="round" />
    <path
      ref="trail"
      :d="routeD"
      fill="none"
      stroke="#007aff"
      stroke-opacity="0.7"
      stroke-width="5"
      stroke-linecap="round"
      :stroke-dasharray="`${TRAIL} ${LOOP - TRAIL}`"
      :stroke-dashoffset="trailOffset"
    />

    <g v-for="(s, i) in seeds" :key="s.src" :transform="`translate(${s.at[0]} ${s.at[1]})`">
      <g :ref="(el) => { if (el) seedEls[i] = el as SVGGElement }" class="seed">
        <image :href="s.src" :x="-s.dw / 2 + 14" :y="-s.dh - 6" :width="s.dw" :height="s.dh" />
      </g>
      <text
        :ref="(el) => { if (el) plusEls[i] = el as SVGTextElement }"
        class="plus"
        x="14"
        y="-74"
        text-anchor="middle"
      >+1</text>
    </g>

    <g ref="walker" :transform="`translate(${pos[0]} ${pos[1]})`">
      <circle ref="ring" r="50" fill="#007aff" fill-opacity="0.14" stroke="#007aff" stroke-opacity="0.35" />
      <circle r="10" fill="#007aff" stroke="#fff" stroke-width="4" />
      <g ref="bubble" class="bubble">
        <path d="M-26 -82 h52 a12 12 0 0 1 12 12 v24 a12 12 0 0 1 -12 12 h-18 l-8 9 l-8 -9 h-18 a12 12 0 0 1 -12 -12 v-24 a12 12 0 0 1 12 -12 Z" fill="#fff" stroke="#00000014" />
        <text x="0" y="-48" text-anchor="middle" class="emoji">{{ emoji }}</text>
      </g>
    </g>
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

.seed,
.plus {
  transform-box: fill-box;
}

.plus {
  font: 600 18px/1 Inter, system-ui, sans-serif;
  fill: #007aff;
  opacity: 0;
}

/* Hidden until a pickup; the reduced-motion still frame shows it instead. */
.bubble {
  transform-box: fill-box;
  transform-origin: 50% 100%;
  opacity: 0;
}

/* Rendered as text so Apple devices draw their own emoji. */
.emoji {
  font-size: 26px;
  font-family: "Apple Color Emoji", "Segoe UI Emoji", "Noto Color Emoji", sans-serif;
}

@media (prefers-reduced-motion: reduce) {
  .bubble {
    opacity: 1;
  }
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
