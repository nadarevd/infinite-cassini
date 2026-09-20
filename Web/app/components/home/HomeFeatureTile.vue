<script setup lang="ts">
/**
 * The art tile above a feature card.
 *
 * Same idea as the product page's phone scenes — one action, looping, nothing
 * to click — but these are fragments of the app rather than whole screens, so
 * they read at a third of the width. The gradient ground is what makes three
 * very different little animations look like one set.
 */
withDefaults(defineProps<{ loop?: number; image?: string }>(), {
  loop: 7,
  image: "halo-3",
});

/** Every scene is drawn against this square, in px, and scaled to fit. */
const STAGE = 300;

const { root, running, reduced } = useSceneLoop(0.2);

/*
 * Scaling the stage needs a unitless number, and CSS cannot produce one from a
 * length: `scale(calc(100cqw / 300))` divides a length by a number, which is
 * still a length, so the whole transform is dropped as invalid. Measuring is
 * the honest way to get a ratio.
 *
 * Scaling as one block, rather than letting the scenes reflow, is deliberate:
 * these compositions are tuned at 300px and a narrow column should shrink them,
 * not rearrange them into something that no longer reads.
 */
const scale = ref(1);
let resize: ResizeObserver | undefined;

onMounted(() => {
  if (!root.value || typeof ResizeObserver === "undefined") return;
  resize = new ResizeObserver(([entry]) => {
    const box = entry?.contentRect;
    if (box) scale.value = Math.min(box.width, box.height) / STAGE;
  });
  resize.observe(root.value);
});

onBeforeUnmount(() => resize?.disconnect());
</script>

<template>
  <div
    ref="root"
    class="tile"
    :class="{ running, still: reduced }"
    :style="{ '--loop': `${loop}s`, '--scale': scale }"
    aria-hidden="true"
  >
    <img class="tile-bg" :src="`/images/gradients/${image}.jpg`" alt="" width="640" height="640" loading="lazy" />
    <div class="tile-art"><slot /></div>
  </div>
</template>

<style scoped>
.tile {
  position: relative;
  aspect-ratio: 1;
  border-radius: 8px;
  overflow: hidden;
  background: #eef1ec;
  /* box-shadow: inset 0 0 0 1px #1d2c2310; */
}

/* An <img> rather than a background-image so it gets `loading="lazy"` and the
   browser's own decoding — these sit well below the fold.
 *
 * Knocked back hard on purpose. At full strength these are phone wallpapers:
 * they read as the subject and the little UI scene on top becomes decoration on
 * a poster. Faded toward the tile's pale base they do the job a backdrop should
 * — give each card its own colour and some depth — while the scene stays the
 * thing you look at. */
.tile-bg {
  position: absolute;
  inset: 0;
  width: 100%;
  height: 100%;
  object-fit: cover;
  opacity: 0.95;
  filter: saturate(1.5);
}

.tile-art {
  position: absolute;
  inset: 0;
}

.tile-art :deep(.stage) {
  position: absolute;
  top: 50%;
  left: 50%;
  width: 300px;
  height: 300px;
  margin: -150px 0 0 -150px;
  transform: scale(var(--scale));
}

/* Paused until the tile is on screen and motion is allowed — see useSceneLoop. */
.tile :deep(*) {
  animation-play-state: paused;
}

.tile.running :deep(*) {
  animation-play-state: running;
}

/*
 * Reduced motion gets a finished scene, not a blank one.
 *
 * Simply pausing leaves every timeline at frame 0, which is the frame before
 * anything has happened: an empty garden card, an empty note bubble. A negative
 * delay seeks a paused animation, so the whole set is held at 70% instead —
 * rows landed, chip open, sentence typed. One number works for all three
 * because every scene holds its finished state from ~66% to ~90%.
 */
.tile.still :deep(*) {
  animation-delay: calc(var(--loop) * -0.7) !important;
}

/* A full-width square would push the copy off a phone screen. The scale follows
   the shorter side, so the scene simply gets smaller rather than cropped. */
@media (max-width: 899px) {
  .tile {
    aspect-ratio: 16 / 10;
  }
}
</style>
