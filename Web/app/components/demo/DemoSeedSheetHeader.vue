<script setup lang="ts">
import { Pause, Play, X } from "@lucide/vue";
import { useDemoStore } from "~/stores/demo";
import type { DemoSeed } from "~/stores/demo";

/**
 * Artwork, title, artist, play, close — one row, as in the app.
 *
 * The play control runs a real 30-second clock and shows it as a ring around
 * the button. `track.previewUrl` is the seam: fill it in and this plays for
 * real instead of just timing it.
 */
const props = defineProps<{ seed: DemoSeed }>();

const emit = defineEmits<{ close: [] }>();

const demo = useDemoStore();
const track = computed(() => demo.track(props.seed.trackId));

const PREVIEW_SECONDS = 30;
const RING = 2 * Math.PI * 21;

const playing = ref(false);
const elapsed = ref(0);
let frame = 0;
let startedAt = 0;

function tick(now: number) {
  elapsed.value = Math.min(PREVIEW_SECONDS, (now - startedAt) / 1000);
  if (elapsed.value >= PREVIEW_SECONDS) {
    playing.value = false;
    elapsed.value = 0;
    return;
  }
  frame = requestAnimationFrame(tick);
}

function toggle() {
  playing.value = !playing.value;
  if (playing.value) {
    startedAt = performance.now() - elapsed.value * 1000;
    frame = requestAnimationFrame(tick);
  } else {
    cancelAnimationFrame(frame);
  }
}

// A new seed is a new track: stop whatever the last one was doing.
watch(
  () => props.seed.id,
  () => {
    cancelAnimationFrame(frame);
    playing.value = false;
    elapsed.value = 0;
  },
);

onBeforeUnmount(() => cancelAnimationFrame(frame));
</script>

<template>
  <div class="header">
    <img
      :src="`/images/${track.art}.webp`"
      :alt="`${track.album} by ${track.artist}`"
      class="art"
      width="200"
      height="200"
    />

    <div class="text">
      <h2 class="title">{{ track.title }}</h2>
      <p class="artist">{{ track.artist }}</p>
    </div>

    <button
      class="play"
      :aria-label="playing ? 'Pause preview' : 'Play preview'"
      @click="toggle"
    >
      <svg class="progress-ring" viewBox="0 0 48 48" aria-hidden="true">
        <circle
          cx="24"
          cy="24"
          r="21"
          fill="none"
          stroke="currentColor"
          stroke-width="2.5"
          stroke-linecap="round"
          :stroke-dasharray="RING"
          :stroke-dashoffset="RING * (1 - elapsed / PREVIEW_SECONDS)"
        />
      </svg>
      <Pause v-if="playing" :size="17" />
      <Play v-else :size="17" />
    </button>

    <button class="dismiss" aria-label="Close" @click="emit('close')">
      <X :size="19" :stroke-width="2.4" />
    </button>
  </div>
</template>

<style scoped>
.header {
  display: flex;
  align-items: center;
  gap: 11px;
  padding: 6px 0 4px;
}

.art {
  width: 60px;
  height: 60px;
  flex-shrink: 0;
  border-radius: 13px;
  object-fit: cover;
  box-shadow: 0 6px 16px rgb(0 0 0 / 0.4);
}

.text {
  flex: 1;
  min-width: 0;
}

.title {
  margin: 0;
  font-size: 22px;
  font-weight: 700;
  letter-spacing: -0.5px;
  line-height: 1.1;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.artist {
  margin: 2px 0 0;
  font-size: 14px;
  color: var(--m-ink-2);
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.play {
  position: relative;
  display: grid;
  place-items: center;
  width: 42px;
  height: 42px;
  flex-shrink: 0;
  border: 0;
  border-radius: 50%;
  background: var(--m-accent);
  color: var(--m-on-accent);
  cursor: pointer;
  transition: transform 160ms var(--m-enter);
}

.play:hover {
  transform: scale(1.06);
}

.play:active {
  transform: scale(0.94);
}

/* The elapsed ring sits just outside the button, so the glyph stays clear.
   Not called `.ring`: Tailwind owns that class name and its utility still
   matches this element through the scope attribute, painting a green box. */
.progress-ring {
  position: absolute;
  inset: -4px;
  width: 50px;
  height: 50px;
  transform: rotate(-90deg);
  color: var(--m-accent);
  opacity: 0.55;
  pointer-events: none;
}

.dismiss {
  display: grid;
  place-items: center;
  width: 28px;
  height: 28px;
  flex-shrink: 0;
  border: 0;
  border-radius: 50%;
  background: transparent;
  color: var(--m-ink-2);
  cursor: pointer;
}

.dismiss:hover {
  color: var(--m-ink);
  background: rgb(246 248 245 / 0.1);
}
</style>
