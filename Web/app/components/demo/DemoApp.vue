<script setup lang="ts">
import { GAME_RULES } from "~/data/demoWorld";
import { useDemoStore } from "~/stores/demo";
import { distanceLabel, type DemoSeed } from "~/stores/demo";
import { vGlass } from "~/utils/demoGlass";

/**
 * The app itself: screens, sheets, and the loop that joins them.
 *
 * This component owns *coordination* only — which screen is up, which sheet is
 * open, what the coach line says next. Every rule lives in the store and every
 * pixel lives in a child, so this file stays readable as the demo grows.
 */
const demo = useDemoStore();
const emit = defineEmits<{ boot: [step: "style" | "tiles" | "seeds"] }>();
/** Always dark: the full-screen demo is drawn dark (web Figma 688:1264), and a
 *  white map behind white-on-glass chrome would be unreadable. */
const appearance = "dark" as const;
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
 * The guide card, derived from where the person actually is in the loop, not
 * a fixed tour. Order matters: the first true branch wins, so the most urgent
 * thing to say is at the top. Four steps: walk, collect, plant, explore.
 */
const COACH_STEPS = 4;
const coach = computed<{ step?: number; title: string; text: string; action?: string } | null>(() => {
  if (tab.value === "garden") {
    return { title: "Your garden", text: "Everything you take stays here, even after it expires out on the map." };
  }
  // Before the world exists there is nothing nearby, and "You found them
  // all" would flash under the loading screen.
  if (plantOpen.value || selected.value || !demo.seeds.length) {
    return null;
  }
  const nearest = demo.nearestCollectable;
  if (!demo.garden.length && nearest) {
    if (nearest.metres <= GAME_RULES.collectRadius) {
      return { step: 2, title: "Collect it.", text: "You're on top of a seed. Collect it and the song is yours for good." };
    }
    return {
      step: 1,
      title: "Walk to a question mark.",
      text: `Click the map to move. Get within ${GAME_RULES.revealRadius} m of a seed and its song plays.`,
      action: "Walk there",
    };
  }
  if (demo.garden.length && !demo.myPlantedSeeds.length) {
    return { step: 3, title: "Plant one of your own.", text: "Leave a song where you're standing for whoever walks by next.", action: "Plant" };
  }
  if (demo.rustleAreas.length && nearest && nearest.metres > GAME_RULES.discoveryRadius) {
    return { step: 4, title: "Follow the rustle.", text: "Past 500 m, only the grass moves where a seed is. Walk toward it." };
  }
  if (nearest) {
    return { step: 4, title: "Keep walking.", text: `The nearest seed is ${distanceLabel(nearest.metres)} away. The compass points to it.` };
  }
  return { step: 4, title: "You found them all.", text: "Everything nearby is collected. Plant one for whoever comes next." };
});

/** Closing the card hides the current tip only; the next one still arrives
 *  when it is earned. Keyed by title, which is unique per tip. */
const dismissedCoach = ref<string | null>(null);
const visibleCoach = computed(() => (coach.value && coach.value.title !== dismissedCoach.value ? coach.value : null));

/** The seed you are standing on, if any: what the reach card offers. */
const inReach = computed(() => {
  if (tab.value !== "map" || selected.value || plantOpen.value) return null;
  const nearest = demo.nearestCollectable;
  if (!nearest || nearest.metres > GAME_RULES.collectRadius) return null;
  return { seed: nearest.seed, metres: Math.round(nearest.metres) };
});

function openInReach() {
  if (inReach.value) onSelect(inReach.value.seed);
}

/** Collect from the card, then open the seed so the reveal is seen: taking a
 *  song you never looked at is not much of a find. */
function collectInReach() {
  const target = inReach.value;
  if (!target) return;
  onCollect(target.seed);
  if (demo.seeds.find((entry) => entry.id === target.seed.id)?.isCollectedByMe) {
    selected.value = demo.seeds.find((entry) => entry.id === target.seed.id) ?? null;
  }
}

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
  dismissedCoach.value = null;
  tab.value = "map";
  locate();
  say("Session reset.");
}
</script>

<template>
  <div class="app meadow-demo demo-app" :data-appearance="appearance">
    <!-- Explore -->
    <div v-show="tab === 'map'" class="screen">
      <ClientOnly>
        <DemoMap
          ref="map"
          :appearance="appearance"
          :selected-id="selected?.id"
          @select="onSelect"
          @user-moved="following = false"
          @boot="(step) => emit('boot', step)"
        />
      </ClientOnly>

      <div class="chrome">
        <div class="brand-row">
          <NuxtLink v-glass="{ radius: 'capsule' }" to="/" class="pill home m-lglass m-press">
            <svg viewBox="0 0 24 24" width="16" height="16" aria-hidden="true">
              <path d="M15 5 8 12l7 7" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" fill="none" />
            </svg>
            Home
          </NuxtLink>
          <div v-glass="{ radius: 'capsule' }" class="pill brand m-lglass">
            <img src="/apple-touch-icon.png" alt="" width="32" height="32" />
            Meadow
          </div>
        </div>

        <div class="controls-row">
          <AppStoreLink class="m-button m-button-primary testflight">Join on TestFlight</AppStoreLink>
          <DemoMapControls
            class="controls"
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
        </div>

        <Transition name="coach">
          <DemoCoach
            v-if="visibleCoach"
            :key="visibleCoach.title"
            class="coach-card"
            :step="visibleCoach.step"
            :total="visibleCoach.step ? COACH_STEPS : undefined"
            :title="visibleCoach.title"
            :text="visibleCoach.text"
            :action="visibleCoach.action"
            @act="runCoachAction"
            @close="dismissedCoach = visibleCoach.title"
          />
        </Transition>
      </div>
    </div>

    <!-- Garden -->
    <div v-show="tab === 'garden'" class="screen">
      <DemoGarden @select="onSelect" @explore="tab = 'map'" />
    </div>

    <!-- The bottom of the screen, stacked so each piece sits on the one under
         it whether or not the others are showing. -->
    <div class="dock">
      <Transition name="reach">
        <DemoReach
          v-if="inReach"
          class="dock-wide"
          :metres="inReach.metres"
          @collect="collectInReach"
          @open="openInReach"
        />
      </Transition>
      <DemoNowPlaying v-if="!selected && !plantOpen" class="dock-narrow" @open="openPlaying" />
      <DemoTabBar
        v-model="tab"
        class="dock-narrow"
        :garden-count="demo.garden.length"
        :can-plant="demo.plantsLeft > 0"
        @plant="plantOpen = true"
        @unavailable="(name) => say(`${name} is in the app. The demo is the map.`)"
      />
    </div>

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

/*
 * The top chrome (web Figma 688:1264). Desktop: Home and Meadow at the top
 * left with the guide card under them, the controls and TestFlight at the top
 * right. The grid's middle column is empty map and must not eat clicks.
 */
.chrome {
  position: absolute;
  z-index: 34;
  inset: 24px 24px auto;
  display: grid;
  grid-template-columns: auto 1fr auto;
  grid-template-areas:
    "brand . controls"
    "coach . .";
  align-items: start;
  row-gap: 18px;
  pointer-events: none;
}

.brand-row {
  grid-area: brand;
  display: flex;
  gap: 12px;
}

.controls-row {
  grid-area: controls;
  display: flex;
  align-items: center;
  gap: 12px;
}

.coach-card {
  grid-area: coach;
  width: 320px;
}

.brand-row > *,
.controls-row > :not(.controls),
.coach-card {
  pointer-events: auto;
}

.pill {
  display: inline-flex;
  align-items: center;
  gap: 8px;
  height: 48px;
  padding: 0 18px 0 14px;
  border-radius: 999px;
  color: var(--m-ink);
  font-size: 15px;
  font-weight: 600;
  letter-spacing: -0.2px;
  text-decoration: none;
}

.home:focus-visible {
  outline: 2px solid #0a84ff;
  outline-offset: 2px;
}

.brand {
  gap: 10px;
  padding: 0 20px 0 8px;
}

.brand img {
  width: 32px;
  height: 32px;
  border-radius: 8px;
  /* glassy-liquid renders images in a glass host as monochrome glyphs; this
     one is the real app icon and keeps its colour. */
  filter: none !important;
  opacity: 1 !important;
}

.controls-row .testflight {
  height: 48px;
  padding: 0 20px;
  font-size: 15px;
}

/* The bottom stack: reach card, Now Playing, tab bar. */
.dock {
  position: absolute;
  z-index: 35;
  left: 50%;
  bottom: max(22px, env(safe-area-inset-bottom));
  transform: translateX(-50%);
  width: min(428px, calc(100% - 32px));
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 12px;
  pointer-events: none;
}

.dock > * {
  pointer-events: auto;
}

.dock-wide {
  width: 100%;
}

.dock-narrow {
  width: min(356px, 100%);
}

.coach-enter-active,
.reach-enter-active {
  transition:
    transform 320ms cubic-bezier(0.34, 1.3, 0.64, 1),
    opacity 200ms ease;
}

.coach-leave-active,
.reach-leave-active {
  transition:
    transform 160ms var(--m-enter),
    opacity 140ms ease;
}

.coach-leave-active {
  position: absolute;
}

.coach-enter-from,
.coach-leave-to {
  opacity: 0;
  transform: translateY(-8px);
}

.reach-enter-from,
.reach-leave-to {
  opacity: 0;
  transform: translateY(12px) scale(0.97);
}

/*
 * Phone (web Figma 688:1655): Home and Meadow, then the compass on the left
 * with the other controls on the right, then the guide, each full width.
 * No TestFlight button: the site's own pages carry it, and here it would
 * crowd the controls off a 390 pt screen.
 */
@media (max-width: 760px) {
  .chrome {
    inset: max(16px, env(safe-area-inset-top)) 16px auto;
    grid-template-columns: 1fr;
    grid-template-areas:
      "brand"
      "controls"
      "coach";
    row-gap: 14px;
  }
  .controls-row {
    width: 100%;
  }
  .controls {
    flex: 1;
  }
  .controls-row .testflight {
    display: none;
  }
  .coach-card {
    width: auto;
  }
  .pill {
    height: 44px;
  }
  .dock {
    width: calc(100% - 32px);
    bottom: max(16px, env(safe-area-inset-bottom));
    gap: 10px;
  }
  .dock-narrow {
    width: 100%;
  }
}
</style>
