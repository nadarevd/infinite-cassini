<script setup lang="ts">
import SeedWalk from '../SeedWalk.vue'

// The 3300 × 810 map extends the original route by 825 units on each side.
// Downtown: [-79.3797, 43.6484], z15. Follow Adelaide E, Church,
// Wellington E and Yonge, including the bends at King.
const streets: [number, number][] = [
  [884, 271], [1045, 227], [1070, 307], [1096, 392],
  [992, 422], [934, 437], [909, 356],
]
const nearby = [
  { skin: 'vinyl', x: 702, y: 373 },
  { skin: 'glossy', x: 1200, y: 251 },
  { skin: 'metallic', x: 1320, y: 399 },
  { skin: 'cherry', x: 779, y: 531 },
  { skin: 'vinyl', x: 1160, y: 543 },
]
</script>

<template>
  <div class="map-layer" aria-hidden="true">
    <svg viewBox="-825 0 3300 810" class="scene" focusable="false">
      <image href="/images/toronto-walk.webp" x="-825" width="3300" height="810" />
      <image v-for="pin in nearby" :key="pin.x"
        :href="`/images/app/markers/marker-${pin.skin}-sm.webp`"
        :x="pin.x - 23" :y="pin.y - 58" width="46" height="58" />
      <SeedWalk :route="streets" :stops="[1, 3, 5]" />
    </svg>
  </div>
</template>

<style scoped>
.map-layer {
  position: absolute;
  inset: 0;
  overflow: hidden;
  pointer-events: none;
  mask-image: linear-gradient(90deg, transparent max(0px, 50% - 640px), #0001 max(32%, 50% - 200px), black min(56%, 50% + 92px));
}
.scene {
  position: absolute;
  /* Keep the route at 55% of the map, with enough streets to fill both edges. */
  width: max(112vw, clamp(3300px, 250vw, 3960px));
  max-width: none;
  top: 50%;
  left: min(73%, 50% + 330px);
  transform: translate(-55%, -40%);
}
@media (min-width: 768px) and (max-width: 1100px) {
  .map-layer { mask-image: linear-gradient(90deg, transparent 27%, #0001 43%, black 58%); }
  .scene { width: 2800px; top: 54%; }
  .scene > image:nth-child(2) { display: none; }
}
@media (max-width: 767px) {
  .map-layer { top: auto; height: 398px; mask-image: linear-gradient(transparent, black 24%); }
  .scene { width: min(2760px, 750vw); left: 50%; }
  .scene > image:last-of-type { display: none; }
}
</style>
