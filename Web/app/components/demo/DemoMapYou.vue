<script setup lang="ts">
import { useDemoStore } from "~/stores/demo";

/**
 * The "you are here" puck, and the two radii around it.
 *
 * The rings are the rules made visible: the wide one is how far seeds show up
 * (150 m), the middle one is where a seed shows its song (80 m), the tight one
 * is how close you have to be to take something (50 m).
 * Both are sized in pixels by the map's current scale, so they stay true
 * distances as it zooms.
 */
defineProps<{
  x: number;
  y: number;
  discoveryRadius: number;
  revealRadius: number;
  collectRadius: number;
}>();

const demo = useDemoStore();
</script>

<template>
  <div
    class="you"
    :class="{ walking: demo.isWalking }"
    :style="{ left: `${x}px`, top: `${y}px` }"
  >
    <span
      class="ring discovery"
      :style="{ width: `${discoveryRadius * 2}px`, height: `${discoveryRadius * 2}px` }"
    />
    <span
      class="ring reveal"
      :style="{ width: `${revealRadius * 2}px`, height: `${revealRadius * 2}px` }"
    />
    <span
      class="ring collect"
      :style="{ width: `${collectRadius * 2}px`, height: `${collectRadius * 2}px` }"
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

.ring {
  position: absolute;
  border-radius: 50%;
  /* No transition: these are redrawn every frame of a walk, and a transition
     would make them lag behind the puck they belong to. */
}

.discovery {
  border: 1px solid rgb(63 217 104 / 0.32);
  background: rgb(63 217 104 / 0.035);
}

.reveal {
  border: 1px dashed rgb(63 217 104 / 0.55);
}

.collect {
  border: 1.5px solid rgb(63 217 104 / 0.85);
  background: rgb(63 217 104 / 0.16);
}

.dot {
  position: absolute;
  width: 16px;
  height: 16px;
  border-radius: 50%;
  background: #fff;
  border: 3px solid var(--m-accent);
  box-shadow: 0 2px 8px rgb(0 0 0 / 0.5);
  transition: transform 160ms var(--m-enter);
}

.walking .dot {
  transform: scale(1.15);
}

.halo {
  position: absolute;
  width: 34px;
  height: 34px;
  border-radius: 50%;
  background: rgb(63 217 104 / 0.22);
  animation: breathe 2.4s ease-in-out infinite;
}

.walking .halo {
  animation-duration: 0.9s;
}

@keyframes breathe {
  0%,
  100% {
    transform: scale(0.75);
    opacity: 0.85;
  }
  50% {
    transform: scale(1.25);
    opacity: 0.35;
  }
}
</style>
