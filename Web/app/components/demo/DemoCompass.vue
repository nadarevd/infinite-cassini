<script setup lang="ts">
import { compassLabel, useDemoStore } from "~/stores/demo";
import { vGlass } from "~/utils/demoGlass";

/**
 * The seed compass (Figma `Map/Seed Compass v2`, 461:262; `SeedCompassButton`):
 * a 44 pt glass circle under Locate whose green tip points at the nearest seed
 * you could still collect, and whose centre says how far. In range it turns
 * green with the seed glyph, and a tap collects.
 *
 * The needle turns the short way round on a spring; under Reduce Motion it
 * jumps.
 */
const emit = defineEmits<{ frame: []; collect: [] }>();

const demo = useDemoStore();
const state = computed(() => demo.compass);

const NAMES = ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"];

/** Unwrapped angle, so 315 → 0 turns +45 rather than −315 (`SeedCompass.unwrapped`). */
const angle = ref(0);
watch(
  () => (state.value.kind === "pointing" ? state.value.bearing : null),
  (bearing) => {
    if (bearing === null) return;
    let delta = (((bearing - angle.value) % 360) + 360) % 360;
    if (delta > 180) delta -= 360;
    angle.value += delta;
  },
  { immediate: true },
);

const speech = computed(() => {
  const s = state.value;
  if (s.kind === "pointing") {
    const distance = s.metres < 1000 ? `${s.metres} metres` : compassLabel(s.metres).replace(" km", " kilometres");
    return { label: "Nearest seed", value: `${distance}, ${NAMES[Math.round(s.bearing / 45) % 8]}` };
  }
  if (s.kind === "inRange") return { label: "Seed in range", value: "Collect" };
  return { label: "Nearest seed", value: "None known nearby" };
});

function tap() {
  if (state.value.kind === "inRange") emit("collect");
  else if (state.value.kind === "pointing") emit("frame");
}
</script>

<template>
  <button
    v-glass="state.kind === 'inRange' ? { radius: 'circle', tint: 'rgb(63 217 104 / 0.85)' } : { radius: 'circle', tint: null }"
    class="compass m-lglass m-press"
    :class="{ 'in-range': state.kind === 'inRange' }"
    :aria-label="`${speech.label}: ${speech.value}`"
    @click="tap"
  >
    <svg v-if="state.kind === 'pointing'" class="needle" viewBox="0 0 44 44" width="44" height="44" :style="{ transform: `rotate(${angle}deg)` }" aria-hidden="true">
      <path d="M22 3.5 26 10.5 18 10.5Z" fill="var(--m-accent)" />
      <path d="M22 40.5 19.5 35.5 24.5 35.5Z" fill="var(--m-ink-3)" />
    </svg>
    <svg v-else-if="state.kind === 'noSeeds'" class="needle" viewBox="0 0 44 44" width="44" height="44" aria-hidden="true">
      <path d="M22 3.5 26 10.5 18 10.5Z" fill="var(--m-ink-4)" />
    </svg>

    <span v-if="state.kind === 'pointing'" class="distance">{{ compassLabel(state.metres) }}</span>
    <svg v-else-if="state.kind === 'inRange'" class="seed" viewBox="0 0 7.245 13.8" width="7.245" height="13.8" aria-hidden="true">
      <path d="M3.6225 0C8.4525 4.025 8.4525 11.5 3.6225 13.8C-1.2075 11.5 -1.2075 4.025 3.6225 0Z" fill="#fff" />
    </svg>
    <span v-else class="dot" />
  </button>
</template>

<style scoped>
.compass {
  position: relative;
  display: grid;
  place-items: center;
  width: 48px;
  height: 48px;
  padding: 0;
  border: 0;
  border-radius: 50%;
  color: var(--m-ink);
  cursor: pointer;
}

.compass:focus-visible {
  outline: 2px solid #0a84ff;
  outline-offset: 2px;
}

/* Before the glass library arrives the CSS frost carries the green. */
.in-range:not([data-liquid]) {
  background: color-mix(in srgb, var(--m-accent) 82%, transparent);
}

.needle {
  position: absolute;
  inset: 0;
  width: 100%;
  height: 100%;
  transition: transform 450ms cubic-bezier(0.34, 1.35, 0.64, 1);
}

.distance {
  width: 38px;
  font-size: 10px;
  font-weight: 600;
  text-align: center;
  white-space: nowrap;
  font-variant-numeric: tabular-nums;
}

.dot {
  width: 4px;
  height: 4px;
  border-radius: 50%;
  background: var(--m-ink-4);
}

@media (max-width: 760px) {
  .compass {
    width: 44px;
    height: 44px;
  }
}

@media (prefers-reduced-motion: reduce) {
  .needle {
    transition: none;
  }
}
</style>
