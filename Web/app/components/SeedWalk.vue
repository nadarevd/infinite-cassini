<script setup lang="ts">
// Both maps use the same 12-second lap. Pickups sit on vertices so angled
// streets and the pricing grid use exactly the same distance calculation.
const { route, stops } = defineProps<{
  route: [number, number][];
  stops: [number, number, number];
}>();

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

// Three seeds on street corners of the route, using the app's own marker art.
const seeds = [
  { src: "/images/app/markers/marker-cherry-sm.webp", w: 133, h: 166 },
  { src: "/images/app/markers/marker-eldertree-sm.webp", w: 141, h: 178 },
  { src: "/images/app/markers/marker-sparkle-sm.webp", w: 124, h: 161 },
].map((s, i) => {
  const stop = stops[i]!;
  const d = segments.slice(0, stop).reduce((sum, segment) => sum + segment.len, 0);
  return { ...s, at: route[stop]!, d, dw: s.w * 0.42, dh: s.h * 0.42 };
});

const EMOJI = ["🤩", "😎", "🥹", "🫨", "🕺", "🎧"];
const PERIOD_MS = 12000;
const TRAIL = Math.min(520, LOOP * 0.35);

const scene = ref<SVGGElement>();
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

let observer: IntersectionObserver | undefined;
let visible = false;

function onVisibility() {
  if (document.hidden || !visible || reduce?.matches) cancelAnimationFrame(raf);
  else start();
}

let reduce: MediaQueryList | undefined;
function onMotionChange() {
  if (reduce?.matches) {
    cancelAnimationFrame(raf);
    pos.value = still;
    trailOffset.value = TRAIL - (seeds[0]!.d - 4);
  } else onVisibility();
}

onMounted(() => {
  reduce = window.matchMedia("(prefers-reduced-motion: reduce)");
  reduce.addEventListener("change", onMotionChange);
  document.addEventListener("visibilitychange", onVisibility);
  observer = new IntersectionObserver(([entry]) => {
    visible = !!entry?.isIntersecting;
    onVisibility();
  });
  observer.observe(scene.value!);
});

onBeforeUnmount(() => {
  cancelAnimationFrame(raf);
  observer?.disconnect();
  reduce?.removeEventListener("change", onMotionChange);
  document.removeEventListener("visibilitychange", onVisibility);
});
</script>

<template>
  <g ref="scene">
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

    <g :transform="`translate(${pos[0]} ${pos[1]})`">
      <circle ref="ring" r="50" fill="#007aff" fill-opacity="0.14" stroke="#007aff" stroke-opacity="0.35" />
      <circle r="10" fill="#007aff" stroke="#fff" stroke-width="4" />
      <g ref="bubble" class="bubble">
        <path d="M-26 -82 h52 a12 12 0 0 1 12 12 v24 a12 12 0 0 1 -12 12 h-18 l-8 9 l-8 -9 h-18 a12 12 0 0 1 -12 -12 v-24 a12 12 0 0 1 12 -12 Z" fill="#fff" stroke="#00000014" />
        <text x="0" y="-48" text-anchor="middle" class="emoji">{{ emoji }}</text>
      </g>
    </g>
  </g>
</template>

<style scoped>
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
</style>
