<script setup lang="ts">
import tuftSvg from "~/assets/demo/rustle-tuft.svg?raw";

/**
 * The rustle (`Rustle`, `RustleAreaView`): grass tufts over the area a seed
 * past 500 m is in, and now and then a gust through one of them.
 *
 * The tuft is Figma `Map/Rustle Tuft` (461:15825), inlined so each blade can
 * turn about its root. A cycle every 6–10 s; the leader takes the full gust
 * with its three leaves flying, the others follow 0.6–1.2 s later at 0.6–0.8
 * strength or sit out, and the lead passes to the next tuft. Reduce Motion
 * keeps the tufts still.
 */
const props = defineProps<{
  point?: { x: number; y: number };
  /** Placement radius on screen: 60% of the area. */
  radius: number;
  index: number;
  areaId: string;
}>();

/** A small seeded generator, so a patch lays out the same way every visit. */
function generator(seed: string) {
  let state = 0;
  for (const char of seed) state = (state * 31 + char.charCodeAt(0)) >>> 0;
  return () => {
    state = (state * 1664525 + 1013904223) >>> 0;
    return state / 2 ** 32;
  };
}

const random = generator(props.areaId);
/** Unit-disc points, uniform by area (`Rustle.randomPoint`). */
const spots = Array.from({ length: 3 }, () => {
  const r = Math.sqrt(random());
  const a = random() * Math.PI * 2;
  return { x: r * Math.cos(a), y: r * Math.sin(a) };
});

/** The zoom ladder: full 44 pt tufts close in, 32 pt further, one sprig far out. */
const tier = computed(() => (props.radius > 40 ? "street" : props.radius > 14 ? "neighbourhood" : "far"));
const tuftWidth = computed(() => ({ street: 44, neighbourhood: 32, far: 20 })[tier.value]);
const shown = computed(() => (tier.value === "far" ? spots.slice(0, 1) : spots));

/** Per tuft: gust key (restarts the animation), strength, delay, leaves. */
const gusts = ref(spots.map(() => ({ key: 0, amp: 0, delay: 0, leaves: false })));
let leader = 0;
let timer: ReturnType<typeof setTimeout> | undefined;

function cycle() {
  if (document.visibilityState === "visible") {
    gusts.value = gusts.value.map((gust, i) => {
      if (i === leader) return { key: gust.key + 1, amp: 1, delay: 0, leaves: tier.value !== "far" };
      if (random() < 0.5) return { ...gust, amp: 0 };
      return { key: gust.key + 1, amp: 0.6 + random() * 0.2, delay: 0.6 + random() * 0.6, leaves: false };
    });
    leader = (leader + 1) % shown.value.length;
  }
  timer = setTimeout(cycle, 6000 + random() * 4000);
}

onMounted(() => {
  if (window.matchMedia?.("(prefers-reduced-motion: reduce)").matches) return;
  // The nearest patch first at 1.2 s; the others spread across one interval.
  timer = setTimeout(cycle, 1200 + (props.index === 0 ? 0 : random() * 10_000));
});
onBeforeUnmount(() => clearTimeout(timer));
</script>

<template>
  <div v-if="point" class="patch" :style="{ left: `${point.x}px`, top: `${point.y}px` }" aria-hidden="true">
    <span
      v-for="(spot, i) in shown"
      :key="`${i}-${gusts[i]!.key}`"
      class="tuft"
      :class="{ gust: gusts[i]!.amp > 0 && gusts[i]!.key > 0, leaves: gusts[i]!.leaves, far: tier === 'far' }"
      :style="{
        left: `${spot.x * radius}px`,
        top: `${spot.y * radius}px`,
        width: `${(tuftWidth * 101) / 64}px`,
        '--amp': gusts[i]!.amp,
        '--delay': `${gusts[i]!.delay}s`,
      }"
      v-html="tuftSvg"
    />
  </div>
</template>

<style scoped>
.patch {
  position: absolute;
  width: 0;
  height: 0;
  pointer-events: none;
}

/* The tuft's root (51, 70 in its 101 × 118 canvas) sits on the spot. */
.tuft {
  position: absolute;
  display: block;
  aspect-ratio: 101 / 118;
  transform: translate(-50.5%, -59.3%);
}

.tuft :deep(svg) {
  display: block;
  width: 100%;
  height: auto;
  overflow: visible;
}

.tuft :deep(g) {
  transform-box: fill-box;
  transform-origin: 50% 100%;
}

.tuft :deep(.leaf-c) {
  opacity: 0;
}

/* One gust, 2.9 s (board 06). Layers run the same keys at their own strength. */
.gust :deep(.front) {
  --layer: 0.7;
  animation: sway 2.9s var(--delay) both;
}

.gust :deep(.mid) {
  --layer: 0.98;
  animation: sway 2.9s var(--delay) both;
}

.gust :deep(.back) {
  --layer: 0.85;
  animation: sway 2.9s calc(var(--delay) + 0.04s) both;
}

.gust :deep(.stem) {
  --layer: 1.12;
  animation: sway 2.9s calc(var(--delay) + 0.04s) both;
}

.gust :deep(.flower) {
  --layer: 1;
  animation: sway 2.9s calc(var(--delay) + 0.04s) both;
}

.leaves :deep(.leaf-a) {
  animation: leaf-a 2.9s both;
}

.leaves :deep(.leaf-b) {
  animation: leaf-b 2.9s both;
}

.leaves :deep(.leaf-c) {
  animation: leaf-c 2.9s both;
}

.far :deep(.leaf) {
  display: none;
}

/* `Rustle.sway`, keyed in seconds over the 2.9 s cycle. */
@keyframes sway {
  0%,
  6.9% {
    transform: rotate(0deg);
  }
  13.1% {
    transform: rotate(calc(5deg * var(--amp) * var(--layer)));
    animation-timing-function: cubic-bezier(0.23, 1, 0.32, 1);
  }
  24.8% {
    transform: rotate(calc(-20deg * var(--amp) * var(--layer)));
  }
  37.9% {
    transform: rotate(calc(9deg * var(--amp) * var(--layer)));
  }
  51.7% {
    transform: rotate(calc(-5deg * var(--amp) * var(--layer)));
  }
  65.5% {
    transform: rotate(calc(1.5deg * var(--amp) * var(--layer)));
  }
  89.7%,
  100% {
    transform: rotate(0deg);
  }
}

/* Leaf flights (`Rustle.leafFlights`): let go at 0.72 / 0.80 / 0.86 s, gone
   by ~2.5 s, fresh leaves fade back 2.6–2.9 s. */
@keyframes leaf-a {
  0%,
  24.8% {
    transform: translate(2px, -4px) rotate(-16deg);
    opacity: 1;
  }
  37.9% {
    transform: translate(-7px, -18px) rotate(40deg);
    opacity: 1;
  }
  55.2% {
    transform: translate(-13px, -34px) rotate(100deg);
    opacity: 0.9;
  }
  82.8% {
    transform: translate(-19px, -48px) rotate(160deg);
    opacity: 0;
  }
  89.6% {
    transform: none;
    opacity: 0;
  }
  100% {
    transform: none;
    opacity: 1;
  }
}

@keyframes leaf-b {
  0%,
  27.6% {
    transform: translate(5px, -5px) rotate(-22deg);
    opacity: 1;
  }
  40.7% {
    transform: translate(11px, -20px) rotate(-60deg);
    opacity: 1;
  }
  57.9% {
    transform: translate(17px, -36px) rotate(-110deg);
    opacity: 0.9;
  }
  85.5% {
    transform: translate(21px, -50px) rotate(-160deg);
    opacity: 0;
  }
  89.6% {
    transform: none;
    opacity: 0;
  }
  100% {
    transform: none;
    opacity: 1;
  }
}

@keyframes leaf-c {
  0%,
  29.7% {
    transform: none;
    opacity: 0;
  }
  42.8% {
    transform: translateY(-14px) rotate(60deg);
    opacity: 1;
  }
  60% {
    transform: translateY(-30px) rotate(130deg);
    opacity: 0.8;
  }
  87.6%,
  100% {
    transform: translateY(-46px) rotate(200deg);
    opacity: 0;
  }
}
</style>
