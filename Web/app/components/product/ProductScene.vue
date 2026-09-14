<script setup lang="ts">
/**
 * A phone running one looping animation.
 *
 * The demo proves the app is real by letting you drive it. These scenes have
 * the opposite job: show one action, in a loop, with nothing to learn and
 * nothing to click. Same phone, same palette, same components' worth of
 * detail — but scripted.
 *
 * Every scene is pure CSS on a shared clock (`--loop`), which means the whole
 * timeline can be stopped by toggling `animation-play-state` in one place:
 * when the phone is off screen, and when the visitor asked for less motion.
 */
withDefaults(defineProps<{ loop?: number }>(), { loop: 9 });

const root = ref<HTMLElement>();
const running = ref(false);
let observer: IntersectionObserver | undefined;

onMounted(() => {
  const reduceMotion = window.matchMedia?.("(prefers-reduced-motion: reduce)");
  if (reduceMotion?.matches) return;

  if (!root.value || typeof IntersectionObserver === "undefined") {
    running.value = true;
    return;
  }
  observer = new IntersectionObserver(
    ([entry]) => (running.value = entry?.isIntersecting ?? false),
    { threshold: 0.35 },
  );
  observer.observe(root.value);
});

onBeforeUnmount(() => observer?.disconnect());
</script>

<template>
  <div
    ref="root"
    class="scene meadow-demo"
    :class="{ running }"
    :style="{ '--loop': `${loop}s` }"
    aria-hidden="true"
  >
    <DemoPhone>
      <div class="scene-screen">
        <slot />
      </div>
    </DemoPhone>
  </div>
</template>

<style scoped>
/*
 * A definite width, not a content-derived one.
 *
 * As a bare flex item the scene sized to its contents, and the phone inside
 * sized itself as a percentage of the scene — each waiting on the other, so
 * both collapsed to nothing. The width is decided here; the phone fills it.
 */
.scene {
  display: flex;
  justify-content: center;
  width: min(300px, 100%);
}

.scene-screen {
  position: absolute;
  inset: 0;
  background: var(--m-paper);
  overflow: hidden;
}

/* Every animated element in every scene, held still until the phone is both
   on screen and allowed to move. */
.scene :deep(*) {
  animation-play-state: paused;
}

.scene.running :deep(*) {
  animation-play-state: running;
}

/* These phones are decoration beside the copy, not the subject, so they sit
   smaller than the demo's. */
.scene :deep(.phone-frame) {
  width: 100%;
}

@media (max-width: 760px) {
  .scene {
    width: min(280px, 100%);
  }
  /* The bezel earns its place here: these are pictures of an app, not the app,
     so the frame is what says "this is a phone screen". */
  .scene :deep(.phone-body) {
    aspect-ratio: 390 / 844;
    height: auto;
    padding: 9px;
    border-radius: 46px;
    background: linear-gradient(150deg, #55585a 0%, #23262a 28%, #17191c 60%, #3a3e42 100%);
    box-shadow:
      0 0 0 1px rgb(255 255 255 / 0.1),
      0 24px 50px rgb(20 28 22 / 0.28);
  }
  .scene :deep(.phone-screen) {
    border-radius: 38px;
  }
  .scene :deep(.phone-island) {
    display: block;
    top: 16px;
    width: 84px;
    height: 24px;
  }
}
</style>
