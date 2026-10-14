<script setup lang="ts">
import { useDemoStore } from "~/stores/demo";

/**
 * You, and the one ring: `UserDotView` and the app's `MapCircle`.
 *
 * Since 0.3.0 the app draws a single circle, because revealing and collecting
 * share the 50 m radius: inside it a seed shows its song and can be taken.
 * The 500 m discovery band is not drawn; the mystery markers inside it, and
 * the rustle beyond it, are how you see where it ends.
 *
 * The ring is sized from the map's scale every frame, so it stays a true
 * 50 m as you zoom.
 */
defineProps<{ x: number; y: number; revealRadius: number }>();

const demo = useDemoStore();
</script>

<template>
  <div class="you" :class="{ walking: demo.isWalking }" :style="{ left: `${x}px`, top: `${y}px` }">
    <span
      class="ring"
      :style="{ width: `${revealRadius * 2}px`, height: `${revealRadius * 2}px` }"
    />
    <span class="halo" />
    <span class="dot" />
  </div>
</template>

<style scoped>
.you {
  position: absolute;
  display: grid;
  place-items: center;
  width: 0;
  height: 0;
  pointer-events: none;
}

/* `accentColor.opacity(0.06)` fill, 0.35 stroke at 1.5 pt: the app's tint is
   system blue on the map. No transition: it is redrawn every frame of a walk. */
.ring {
  position: absolute;
  border-radius: 50%;
  border: 1.5px solid rgb(10 132 255 / 0.45);
  background: rgb(10 132 255 / 0.08);
}

.halo {
  position: absolute;
  width: 44px;
  height: 44px;
  border-radius: 50%;
  background: rgb(10 132 255 / 0.25);
  animation: pulse 1.4s ease-in-out infinite alternate;
}

.dot {
  position: absolute;
  width: 16px;
  height: 16px;
  border-radius: 50%;
  background: #0a84ff;
  box-shadow:
    0 0 0 3px #fff,
    0 1px 4px 3px rgb(0 0 0 / 0.22);
}

@keyframes pulse {
  from {
    transform: scale(0.8);
    opacity: 0.6;
  }
  to {
    transform: scale(1.25);
    opacity: 0.2;
  }
}

@media (prefers-reduced-motion: reduce) {
  .halo {
    animation: none;
  }
}
</style>
