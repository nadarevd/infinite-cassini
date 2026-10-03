<script setup lang="ts">
import { Check, Leaf, TreePine } from "@lucide/vue";
import { useDemoStore } from "~/stores/demo";
import { distanceLabel, growthStage, type DemoSeed } from "~/stores/demo";

/**
 * A seed on the map.
 *
 * Two states, and the difference between them is the entire product:
 *
 * - **Unresolved** — outside your discovery radius. You can see that something
 *   is there and nothing else. No artist, no artwork, no title.
 * - **Resolved** — you got within 200 m, so it opens into album art in a ring
 *   coloured by growth stage, with a stem so it reads as planted.
 *
 * Mirrors `SeedMarkerView.swift`: ring colour and artwork size both come from
 * the growth stage, and a collected seed goes green with a check.
 */
const props = defineProps<{
  seed: DemoSeed;
  point?: { x: number; y: number };
}>();

const emit = defineEmits<{ select: [] }>();

const demo = useDemoStore();

const revealed = computed(() => demo.isRevealed(props.seed));
const stage = computed(() => growthStage(props.seed.pickUpCount));
const isMine = computed(() => props.seed.planterId === "you");
const collected = computed(() => props.seed.isCollectedByMe);
const metres = computed(() => demo.distanceTo(props.seed));
const inReach = computed(() => demo.reach(props.seed) === "collectable");

const ringColor = computed(() => {
  if (collected.value) return "var(--m-accent)";
  switch (stage.value) {
    case "bloom":
      return "var(--m-bloom)";
    case "tree":
      return "var(--m-tree)";
    default:
      return "var(--m-accent)";
  }
});

const artSize = computed(() => {
  switch (stage.value) {
    case "bloom":
      return 46;
    case "tree":
      return 52;
    default:
      return 40;
  }
});

const art = computed(() => `/images/${demo.track(props.seed.trackId).art}.webp`);

const label = computed(() => {
  if (!revealed.value) return `Undiscovered seed, ${distanceLabel(metres.value)} away`;
  const track = demo.track(props.seed.trackId);
  return `${track.title} by ${track.artist}, ${distanceLabel(metres.value)} away`;
});
</script>

<template>
  <button
    v-if="point"
    class="marker"
    :class="{ 'in-reach': inReach && !collected }"
    :style="{ left: `${point.x}px`, top: `${point.y}px` }"
    :aria-label="label"
    @click.stop="emit('select')"
  >
    <!-- Unresolved: presence without identity. -->
    <span v-if="!revealed" class="unknown">
      <span class="unknown-dot" />
      <span class="unknown-pulse" />
    </span>

    <!-- Resolved. -->
    <span v-else class="resolved">
      <span
        class="art-ring"
        :style="{
          '--ring': ringColor,
          width: `${artSize}px`,
          height: `${artSize}px`,
        }"
      >
        <img :src="art" :alt="''" class="art" loading="lazy" width="200" height="200" />
        <span v-if="collected" class="badge badge-done"><Check :size="9" :stroke-width="4" /></span>
        <span v-else-if="stage === 'tree'" class="badge" :style="{ background: ringColor }">
          <TreePine :size="9" />
        </span>
        <span v-else-if="stage === 'bloom'" class="badge" :style="{ background: ringColor }">
          <Leaf :size="9" />
        </span>
        <span v-if="isMine" class="mine">yours</span>
      </span>
      <span class="stem" :style="{ background: ringColor }" />
    </span>
  </button>
</template>

<style scoped>
.marker {
  position: absolute;
  /* The anchor is the stem's tip — the point on the ground it is planted at. */
  transform: translate(-50%, -100%);
  padding: 0;
  border: 0;
  background: none;
  pointer-events: auto;
  cursor: pointer;
  transition: transform 160ms var(--m-enter);
}

.marker:hover {
  transform: translate(-50%, -100%) scale(1.06);
}

.marker:active {
  transform: translate(-50%, -100%) scale(0.97);
}

.marker:focus-visible {
  outline: 2px solid var(--m-accent);
  outline-offset: 4px;
  border-radius: 8px;
}

/* Unresolved ---------------------------------------------------------- */

.unknown {
  position: relative;
  display: grid;
  place-items: center;
  width: 26px;
  height: 26px;
  margin-bottom: 8px;
}

.unknown-dot {
  width: 11px;
  height: 11px;
  border-radius: 50%;
  background: rgb(246 248 245 / 0.34);
  border: 1px solid rgb(246 248 245 / 0.5);
  box-shadow: 0 2px 6px rgb(0 0 0 / 0.5);
}

.unknown-pulse {
  position: absolute;
  inset: 0;
  border-radius: 50%;
  border: 1px solid rgb(246 248 245 / 0.3);
  animation: unknown-breathe 2.8s ease-in-out infinite;
}

@keyframes unknown-breathe {
  0%,
  100% {
    transform: scale(0.6);
    opacity: 0.7;
  }
  50% {
    transform: scale(1);
    opacity: 0.15;
  }
}

/* Resolved ------------------------------------------------------------ */

.resolved {
  display: flex;
  flex-direction: column;
  align-items: center;
  animation: resolve 320ms var(--m-enter) both;
}

@keyframes resolve {
  from {
    transform: scale(0.4);
    opacity: 0;
  }
  to {
    transform: scale(1);
    opacity: 1;
  }
}

.art-ring {
  position: relative;
  display: block;
  border-radius: 50%;
  border: 3px solid var(--ring);
  box-shadow: 0 4px 8px rgb(0 0 0 / 0.45);
}

.art {
  width: 100%;
  height: 100%;
  border-radius: 50%;
  object-fit: cover;
  display: block;
}

.badge {
  position: absolute;
  top: -3px;
  right: -5px;
  display: grid;
  place-items: center;
  width: 15px;
  height: 15px;
  border-radius: 50%;
  color: #fff;
}

.badge-done {
  background: var(--m-accent);
  color: var(--m-on-accent);
}

.mine {
  position: absolute;
  bottom: -7px;
  left: 50%;
  transform: translateX(-50%);
  padding: 1px 5px;
  border-radius: 999px;
  background: var(--m-accent);
  color: var(--m-on-accent);
  font-size: 8px;
  font-weight: 700;
  letter-spacing: 0.02em;
}

.stem {
  width: 3px;
  height: 8px;
  border-radius: 0 0 2px 2px;
}

/* Close enough to take: the marker says so before the sheet does. */
.in-reach .art-ring::after {
  content: "";
  position: absolute;
  inset: -7px;
  border-radius: 50%;
  border: 2px solid var(--m-accent);
  animation: reach-pulse 1.6s var(--m-enter) infinite;
}

@keyframes reach-pulse {
  0% {
    transform: scale(0.9);
    opacity: 0.9;
  }
  100% {
    transform: scale(1.35);
    opacity: 0;
  }
}
</style>
