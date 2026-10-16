<script setup lang="ts">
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
const appearance = useDemoAppearance();
/** Locate is tinted while the map follows you; dragging the map ends it. */
const following = ref(true);

const tab = ref<"map" | "garden">("map");
const selected = ref<DemoSeed | null>(null);
const plantOpen = ref(false);
const toast = ref<string | null>(null);

const map = ref<{
  walkTo: (lat: number, lng: number) => void;
  centreOnYou: () => void;
  zoomBy: (delta: number) => void;
  frame: (seed: DemoSeed) => void;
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
      return { text: "You're on top of a seed. Tap it, or the green compass, to take it." };
    }
    return {
      text: `Every "?" is a song someone left. Walk within ${GAME_RULES.revealRadius} m to reveal it. Tap the map to walk.`,
      action: "Walk there",
    };
  }
  if (demo.garden.length && !demo.myPlantedSeeds.length) {
    return { text: "That one's yours now. Leave one of your own where you're standing.", action: "Plant" };
  }
  if (demo.rustleAreas.length && nearest && nearest.metres > GAME_RULES.discoveryRadius) {
    return { text: "Past 500 m, only the grass rustles where a seed is. Walk toward it." };
  }
  if (nearest) {
    return { text: `Nearest seed is ${distanceLabel(nearest.metres)} away. The compass points to it.` };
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
  // A mystery has nothing to show yet: walking is the only move.
  if (demo.visibility(seed) !== "revealed") {
    say("Something's planted here. Get closer to see what.");
    walkToSeed(seed);
    return;
  }
  selected.value = seed;
  demo.play(seed.id);
}

function onCollect(seed: DemoSeed) {
  const verdict = demo.collect(seed.id);
  if (verdict === ("collected" as typeof verdict)) {
    demo.play(seed.id);
    say(`Collected “${demo.track(seed.trackId).title}”. It's yours for good.`);
  } else {
    say(demo.reachLabel(seed));
  }
}

function onCompassFrame() {
  const state = demo.compass;
  if (state.kind === "pointing") {
    following.value = false;
    map.value?.frame(state.seed);
  }
}

function onCompassCollect() {
  const state = demo.compass;
  if (state.kind === "inRange") onCollect(state.seed);
}

function locate() {
  following.value = true;
  map.value?.centreOnYou();
}

function openPlaying(seedId: string) {
  const seed = demo.seeds.find((entry) => entry.id === seedId);
  if (seed) selected.value = seed;
}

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
  say(`Planted “${demo.track(trackId).title}” here. It lasts 5 days on a free account, 30 with Meadow+.`);
}

function restart() {
  demo.reset();
  selected.value = null;
  plantOpen.value = false;
  tab.value = "map";
  locate();
  say("Session reset.");
}
</script>

<template>
  <div class="app meadow-demo demo-app" :data-appearance="appearance">
    <DemoStatusBar />

    <!-- Explore -->
    <div v-show="tab === 'map'" class="screen">
      <ClientOnly>
        <DemoMap
          ref="map"
          :appearance="appearance"
          :selected-id="selected?.id"
          @select="onSelect"
          @user-moved="following = false"
        />
        <template #fallback>
          <div class="map-loading">Loading map…</div>
        </template>
      </ClientOnly>

      <div class="top-stack">
        <DemoMapControls
          :following="following"
          :can-zoom-in="canZoomIn"
          :can-zoom-out="canZoomOut"
          @locate="locate"
          @zoom="(delta) => map?.zoomBy(delta)"
          @reset="restart"
          @frame="onCompassFrame"
          @collect="onCompassCollect"
          @unavailable="(name) => say(`${name} is in the app. The demo is the map.`)"
        />

        <DemoCoach
          v-if="coach"
          class="coach-line"
          :text="coach.text"
          :action="coach.action"
          @act="runCoachAction"
        />
      </div>
    </div>

    <!-- Garden -->
    <div v-show="tab === 'garden'" class="screen">
      <DemoGarden @select="onSelect" @explore="tab = 'map'" />
    </div>

    <DemoNowPlaying v-if="!selected && !plantOpen" @open="openPlaying" />

    <DemoTabBar
      v-model="tab"
      :garden-count="demo.garden.length"
      :can-plant="demo.plantsLeft > 0"
      @plant="plantOpen = true"
      @unavailable="(name) => say(`${name} is in the app. The demo is the map.`)"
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
  inset: 62px 0 auto;
  display: flex;
  flex-direction: column;
  gap: 10px;
  pointer-events: none;
}

/* The app's explainer card sits under the button row (and the compass
   hanging under Locate), inset 16 pt. */
.coach-line {
  margin: 0 16px;
  pointer-events: auto;
}

/* Bare mode: no status bar above, but the site's own header floats over the
   map here, so the stack clears that instead. */
@media (max-width: 760px) {
  .top-stack {
    inset: 78px 0 auto;
  }
}
</style>
