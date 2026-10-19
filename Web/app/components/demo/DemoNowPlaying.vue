<script setup lang="ts">
import { useDemoStore } from "~/stores/demo";
import { vGlass } from "~/utils/demoGlass";

/**
 * The Now Playing pill (Figma `Now Playing/Accessory` 282:24, Placement =
 * Expanded; `NowPlayingAccessory` + `PlayerPillContent`): the tab bar's
 * accessory, a 48 pt glass capsule above the bar. A 32 pt cover with 9 pt
 * corners, the title at 15 semibold over the artist at 13, and a bare play
 * glyph. Tap opens the seed again.
 *
 * Silent: the demo has no licence for previews, so play only toggles.
 */
const emit = defineEmits<{ open: [seedId: string] }>();

const demo = useDemoStore();

const seed = computed(() => {
  const playing = demo.nowPlaying;
  return playing ? demo.seeds.find((entry) => entry.id === playing.seedId) : undefined;
});
const track = computed(() => (seed.value ? demo.track(seed.value.trackId) : undefined));
</script>

<template>
  <Transition name="pill">
    <div v-if="seed && track" v-glass="{ radius: 'capsule' }" class="pill m-lglass">
      <button class="open" :aria-label="`Now playing: ${track.title} by ${track.artist}. Open`" @click="emit('open', seed.id)">
        <img class="cover" :src="`/images/${track.art}.webp`" alt="" width="32" height="32" />
        <span class="text">
          <span class="title">{{ track.title }}</span>
          <span class="artist">{{ track.artist }}</span>
        </span>
      </button>
      <button
        class="play"
        :aria-label="demo.nowPlaying?.isPlaying ? 'Pause' : 'Play'"
        @click="demo.togglePlaying()"
      >
        <svg v-if="demo.nowPlaying?.isPlaying" viewBox="0 0 24 24" width="22" height="22" aria-hidden="true">
          <rect x="6" y="4.5" width="4" height="15" rx="1.2" fill="currentColor" />
          <rect x="14" y="4.5" width="4" height="15" rx="1.2" fill="currentColor" />
        </svg>
        <svg v-else viewBox="0 0 24 24" width="22" height="22" aria-hidden="true">
          <path d="M7 4.8v14.4c0 .9 1 1.4 1.7.9l11-7.2c.6-.4.6-1.4 0-1.8l-11-7.2C8 3.4 7 3.9 7 4.8Z" fill="currentColor" />
        </svg>
      </button>
    </div>
  </Transition>
</template>

<style scoped>
/* Placed by DemoApp's dock, which stacks it between the reach card and the
   tab bar. */
.pill {
  width: 100%;
  display: flex;
  align-items: center;
  height: 48px;
  border-radius: 999px;
}

.open {
  flex: 1;
  display: flex;
  align-items: center;
  gap: 12px;
  min-width: 0;
  height: 100%;
  padding: 0 0 0 10px;
  border: 0;
  border-radius: 999px 0 0 999px;
  background: none;
  color: var(--m-ink);
  font-family: inherit;
  text-align: left;
  cursor: pointer;
}

.cover {
  flex: none;
  width: 32px;
  height: 32px;
  border-radius: 9px;
  object-fit: cover;
}

.text {
  display: flex;
  flex-direction: column;
  min-width: 0;
}

.title,
.artist {
  overflow: hidden;
  white-space: nowrap;
  text-overflow: ellipsis;
}

.title {
  font-size: 15px;
  font-weight: 600;
  letter-spacing: -0.2px;
  line-height: 19px;
}

.artist {
  font-size: 13px;
  line-height: 16px;
  color: var(--m-ink-2);
}

.play {
  display: grid;
  place-items: center;
  width: 40px;
  height: 40px;
  margin-right: 6px;
  padding: 0;
  border: 0;
  background: none;
  color: var(--m-ink);
  cursor: pointer;
  transition: transform 260ms cubic-bezier(0.34, 1.56, 0.64, 1);
}

.play:active {
  transform: scale(0.88);
}

.open:focus-visible,
.play:focus-visible {
  outline: 2px solid #0a84ff;
  outline-offset: -2px;
}

.pill-enter-active,
.pill-leave-active {
  transition:
    transform 360ms cubic-bezier(0.34, 1.2, 0.64, 1),
    opacity 200ms ease;
}

.pill-enter-from,
.pill-leave-to {
  transform: translateY(16px) scale(0.96);
  opacity: 0;
}
</style>
