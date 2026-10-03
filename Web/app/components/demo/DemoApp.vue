<script setup lang="ts">
import { Crosshair, Minus, Plus, RotateCcw } from "@lucide/vue";
import { GAME_RULES } from "~/data/demoWorld";
import { useDemoStore } from "~/stores/demo";
import { distanceLabel, type DemoSeed } from "~/stores/demo";

/**
 * The app itself: screens, sheets, and the loop that joins them.
 *
 * This component owns *coordination* only — which screen is up, which sheet is
 * open, what the coach line says next. Every rule lives in the store and every
 * pixel lives in a child, so this file stays readable as the demo grows.
 */
const demo = useDemoStore();

const tab = ref<"map" | "garden">("map");
const selected = ref<DemoSeed | null>(null);
const plantOpen = ref(false);
const toast = ref<string | null>(null);

const map = ref<{
  walkTo: (lat: number, lng: number) => void;
  centreOnYou: () => void;
  zoomBy: (delta: number) => void;
  zoom: number;
  minZoom: number;
  maxZoom: number;
}>();

/** A zoom button with nowhere left to go is disabled rather than silently
 *  inert, because a map stopping dead under a working-looking button reads as a
 *  broken demo. The 0.01 slack absorbs MapLibre's own float drift at a stop. */
const canZoomIn = computed(() => !map.value || map.value.zoom < map.value.maxZoom - 0.01);
const canZoomOut = computed(() => !map.value || map.value.zoom > map.value.minZoom + 0.01);

let toastTimer: ReturnType<typeof setTimeout> | undefined;
function say(message: string) {
  clearTimeout(toastTimer);
  toast.value = message;
  toastTimer = setTimeout(() => (toast.value = null), 2600);
}

onMounted(() => demo.start());
onBeforeUnmount(() => clearTimeout(toastTimer));

/**
 * The coach line, derived from where the person actually is in the loop —
 * not a fixed tour. Order matters: the first true branch wins, so the most
 * urgent thing to say is at the top.
 */
const coach = computed(() => {
  if (tab.value === "garden") {
    return { text: "Everything you take stays here, even after it expires out on the map." };
  }
  if (plantOpen.value || selected.value) {
    return null;
  }
  const nearest = demo.nearestCollectable;
  if (!demo.garden.length && nearest) {
    if (nearest.metres <= GAME_RULES.collectRadius) {
      return { text: "You're on top of a seed. Tap it to see what someone left here." };
    }
    if (demo.isRevealed(nearest.seed)) {
      return {
        text: `Nearest seed is ${distanceLabel(nearest.metres)} away. Tap the map to walk.`,
        action: "Walk there",
      };
    }
    return {
      text: `Tap the map to walk. Seeds only open up once you're within ${GAME_RULES.revealRadius} m of them.`,
      action: "Walk there",
    };
  }
  if (demo.garden.length && !demo.myPlantedSeeds.length) {
    return { text: "That one's yours now. Leave one of your own where you're standing.", action: "Plant" };
  }
  if (nearest) {
    return { text: `${demo.seeds.length} seeds around here. Nearest is ${distanceLabel(nearest.metres)} away.` };
  }
  return { text: "You've collected everything nearby. Plant one for whoever comes next." };
});

function runCoachAction() {
  const action = coach.value?.action;
  if (action === "Plant") {
    plantOpen.value = true;
    return;
  }
  const nearest = demo.nearestCollectable;
  if (nearest) walkToSeed(nearest.seed);
}

/** Walk to the edge of the collect radius rather than onto the seed itself —
 *  standing exactly on top of a marker hides it behind your own puck. */
function walkToSeed(seed: DemoSeed) {
  const from = demo.you;
  const metres = demo.distanceTo(seed);
  const stopShort = Math.min(metres, Math.max(0, metres - GAME_RULES.collectRadius * 0.55));
  const t = metres === 0 ? 0 : stopShort / metres;
  map.value?.walkTo(
    from.lat + (seed.lat - from.lat) * t,
    from.lng + (seed.lng - from.lng) * t,
  );
}

function onSelect(seed: DemoSeed) {
  // An unresolved seed has nothing to show yet — walking is the only move.
  if (!demo.isRevealed(seed)) {
    say("Too far to make out. Walk closer.");
    walkToSeed(seed);
    return;
  }
  selected.value = seed;
}

function onCollect(seed: DemoSeed) {
  const verdict = demo.collect(seed.id);
  if (verdict === ("collected" as typeof verdict)) {
    say(`Collected “${demo.track(seed.trackId).title}”. It's yours for good.`);
  } else {
    say(demo.reachLabel(seed));
  }
}

/*
 * Walk far enough away and the seed you had open closes.
 *
 * Discovery runs on distance in both directions now, so a sheet left open
 * after you have left the radius would be showing the title, artist and note
 * of a seed the map has gone back to drawing as an anonymous dot. The sheet is
 * the detail view of something you can no longer make out, so it goes.
 */
watch(
  () => (selected.value ? demo.isRevealed(selected.value) : true),
  (stillThere) => {
    if (stillThere) return;
    selected.value = null;
    say("Out of range. It's just a dot again.");
  },
);

function onWalkToSelected(seed: DemoSeed) {
  selected.value = null;
  walkToSeed(seed);
  // Reopen on arrival so the walk reads as progress, not as losing your place.
  const stop = watch(
    () => demo.isWalking,
    (walking) => {
      if (!walking) {
        selected.value = demo.seeds.find((entry) => entry.id === seed.id) ?? null;
        stop();
      }
    },
  );
}

function onPlanted(trackId: string) {
  tab.value = "map";
  say(`Planted “${demo.track(trackId).title}” here. It lasts seven days.`);
}

function restart() {
  demo.reset();
  selected.value = null;
  plantOpen.value = false;
  tab.value = "map";
  map.value?.centreOnYou();
  say("Session reset.");
}
</script>

<template>
  <div class="app meadow-demo">
    <DemoStatusBar />

    <!-- Explore -->
    <div v-show="tab === 'map'" class="screen">
      <ClientOnly>
        <DemoMap ref="map" @select="onSelect" />
        <template #fallback>
          <div class="map-loading">Loading map…</div>
        </template>
      </ClientOnly>

      <div class="top-stack">
        <DemoCoach
          v-if="coach"
          :text="coach.text"
          :action="coach.action"
          @act="runCoachAction"
        />

        <div class="map-controls">
          <!-- A pair, joined into one pill the way the app draws them: two
               separate round buttons at this size read as two unrelated tools. -->
          <div class="zoom-pair m-glass">
            <button aria-label="Zoom in" :disabled="!canZoomIn" @click="map?.zoomBy(1)">
              <Plus :size="16" />
            </button>
            <span class="zoom-split" aria-hidden="true" />
            <button aria-label="Zoom out" :disabled="!canZoomOut" @click="map?.zoomBy(-1)">
              <Minus :size="16" />
            </button>
          </div>

          <button class="control m-glass" aria-label="Centre on me" @click="map?.centreOnYou()">
            <Crosshair :size="16" />
          </button>
          <button class="control m-glass" aria-label="Reset the demo" @click="restart">
            <RotateCcw :size="15" />
          </button>
        </div>
      </div>

      <div class="radius-key m-glass">
        <span class="key-row"><i class="swatch collect" />{{ GAME_RULES.collectRadius }} m · take it</span>
        <span class="key-row"><i class="swatch reveal" />{{ GAME_RULES.revealRadius }} m · hear it</span>
        <span class="key-row"><i class="swatch discover" />{{ GAME_RULES.discoveryRadius }} m · see it</span>
      </div>
    </div>

    <!-- Garden -->
    <div v-show="tab === 'garden'" class="screen">
      <DemoGarden @select="onSelect" @explore="tab = 'map'" />
    </div>

    <DemoTabBar
      v-model="tab"
      :garden-count="demo.garden.length"
      :can-plant="demo.plantsLeft > 0"
      @plant="plantOpen = true"
    />

    <DemoSeedSheet
      :seed="selected"
      @close="selected = null"
      @collect="onCollect"
      @walk-to="onWalkToSelected"
    />

    <DemoPlantSheet :open="plantOpen" @close="plantOpen = false" @planted="onPlanted" />

    <DemoToast :message="toast" />
  </div>
</template>

<style scoped>
.app {
  position: absolute;
  inset: 0;
  background: var(--m-paper);
  overflow: hidden;
  user-select: none;
}

.screen {
  position: absolute;
  inset: 0;
}

.map-loading {
  display: grid;
  place-items: center;
  height: 100%;
  color: var(--m-ink-2);
  font-size: 13px;
}

.top-stack {
  position: absolute;
  z-index: 34;
  inset: 62px 12px auto;
  display: flex;
  flex-direction: column;
  gap: 8px;
  pointer-events: none;
}

/* The stack itself is click-through so the map underneath stays draggable;
   its children take their own clicks back. */
.top-stack > * {
  pointer-events: auto;
}

.map-controls {
  display: flex;
  align-self: flex-end;
  flex-direction: column;
  gap: 8px;
}

/*
 * The zoom pair.
 *
 * One rounded column with a hairline between the halves, rather than two
 * pills: it is a single control with two directions, and spacing them apart
 * made the map look like it had four unrelated buttons stacked down its edge.
 */
.zoom-pair {
  display: flex;
  flex-direction: column;
  border-radius: 19px;
  overflow: hidden;
}

.zoom-pair button {
  display: grid;
  place-items: center;
  width: 38px;
  height: 36px;
  background: transparent;
  border: 0;
  color: var(--m-ink);
  cursor: pointer;
}

.zoom-pair button:disabled {
  opacity: 0.35;
  cursor: default;
}

.zoom-split {
  height: 1px;
  margin-inline: 8px;
  background: rgb(246 248 245 / 0.14);
}

.control {
  display: grid;
  place-items: center;
  width: 38px;
  height: 38px;
  border-radius: 50%;
  color: var(--m-ink);
  cursor: pointer;
}

.radius-key {
  position: absolute;
  z-index: 33;
  left: 12px;
  bottom: 106px;
  display: flex;
  flex-direction: column;
  gap: 5px;
  padding: 9px 11px;
  border-radius: 13px;
  font-size: 9.5px;
  color: var(--m-ink-2);
  font-variant-numeric: tabular-nums;
}

.key-row {
  display: flex;
  align-items: center;
  gap: 6px;
}

.swatch {
  width: 9px;
  height: 9px;
  border-radius: 50%;
  border: 1px solid var(--m-accent);
}

.swatch.collect {
  background: rgb(63 217 104 / 0.4);
}

.swatch.reveal {
  border-style: dashed;
  background: transparent;
}

.swatch.discover {
  background: rgb(63 217 104 / 0.08);
  opacity: 0.6;
}

/* Bare mode: no status bar above, but the site's own header floats over the
   map here, so the stack clears that instead — 10px of offset plus a 56px pill
   plus the same 12px breathing room the rest of the stack uses. */
@media (max-width: 760px) {
  .top-stack {
    inset: 78px 12px auto;
  }
}
</style>
