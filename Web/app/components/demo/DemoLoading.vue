<script setup lang="ts">
/**
 * The loading screen (Figma 689:1374 desktop, 689:1552 mobile).
 *
 * It sits over the map while the map assembles behind it, so the first thing
 * anyone sees of the app is finished, not tiles popping in under half-built
 * chrome. The bar is the caller's real boot progress; it fades out 300 ms
 * after reaching 100.
 *
 * Past 8 s it says so and offers a retry, because a bar stuck at 55% with no
 * words reads as a crash.
 */
const props = defineProps<{ progress: number }>();

const done = computed(() => props.progress >= 100);
const gone = ref(false);
const slow = ref(false);
let slowTimer: ReturnType<typeof setTimeout> | undefined;
let fadeTimer: ReturnType<typeof setTimeout> | undefined;

onMounted(() => {
  slowTimer = setTimeout(() => (slow.value = !done.value), 8000);
});
watch(done, (now) => {
  if (!now) return;
  slow.value = false;
  clearTimeout(slowTimer);
  fadeTimer = setTimeout(() => (gone.value = true), 320);
});
onBeforeUnmount(() => {
  clearTimeout(slowTimer);
  clearTimeout(fadeTimer);
});

/** A full reload rather than re-running steps in place: the slow part is
 *  almost always the network, and a fresh load is the honest retry. */
function retry() {
  window.location.reload();
}
</script>

<template>
  <div v-if="!gone" class="loading" :class="{ done }" :aria-hidden="done ? 'true' : undefined">
    <NuxtLink to="/" class="home">‹ Home</NuxtLink>
    <div class="center">
      <img class="icon" src="/apple-touch-icon.png" alt="" width="60" height="60" />
      <h1 class="title">Loading Meadow</h1>
      <div
        class="track"
        role="progressbar"
        aria-label="Loading Meadow"
        aria-valuemin="0"
        aria-valuemax="100"
        :aria-valuenow="progress"
      >
        <div class="bar" :style="{ transform: `scaleX(${progress / 100})` }" />
      </div>
      <p v-if="!slow" class="status" role="status">Finding seeds near Toronto…</p>
      <template v-else>
        <p class="status" role="status">Still loading. Your connection may be slow.</p>
        <button class="m-button m-button-secondary retry" @click="retry">Retry</button>
      </template>
    </div>
  </div>
</template>

<style scoped>
.loading {
  position: absolute;
  inset: 0;
  z-index: 100;
  display: grid;
  place-items: center;
  /* Mostly opaque so the map assembling underneath reads as texture, not as
     something to look at yet. */
  background: rgb(11 13 14 / 0.88);
  transition: opacity 300ms ease;
}

.loading.done {
  opacity: 0;
  pointer-events: none;
}

.home {
  position: absolute;
  top: max(20px, env(safe-area-inset-top));
  left: 24px;
  color: var(--m-ink);
  font-size: 13px;
  font-weight: 500;
  text-decoration: none;
  opacity: 0.85;
}

.home:hover {
  opacity: 1;
}

.home:focus-visible,
.retry:focus-visible {
  outline: 2px solid #0a84ff;
  outline-offset: 3px;
  border-radius: 6px;
}

.center {
  display: flex;
  flex-direction: column;
  align-items: center;
  padding: 0 24px;
  text-align: center;
}

.icon {
  width: 60px;
  height: 60px;
  border-radius: 14px;
}

.title {
  margin: 22px 0 14px;
  color: var(--m-ink);
  font-size: 17px;
  font-weight: 700;
  letter-spacing: -0.2px;
}

.track {
  width: 176px;
  height: 4px;
  overflow: hidden;
  border-radius: 999px;
  background: rgb(255 255 255 / 0.14);
}

.bar {
  height: 100%;
  border-radius: inherit;
  background: var(--m-accent);
  transform-origin: left center;
  transition: transform 260ms var(--m-enter);
}

.status {
  margin: 12px 0 0;
  color: var(--m-ink-2);
  font-size: 11.5px;
}

.retry {
  margin-top: 14px;
}

@media (prefers-reduced-motion: reduce) {
  .bar {
    transition: none;
  }
}
</style>
