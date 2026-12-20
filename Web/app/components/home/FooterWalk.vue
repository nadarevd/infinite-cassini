<script setup lang="ts">
import SeedWalk from '../SeedWalk.vue'

const overview = ref(false)
// Pixels in the same 1650 × 810 viewBox as the 2x OpenFreeMap export.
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
// Regional view: [-79.71, 43.715], z9.95. Pins represent demo seeds.
const region = [
  { skin: 'vinyl', x: 930, y: 603 },
  { skin: 'glossy', x: 810, y: 443 },
  { skin: 'sparkle', x: 1098, y: 311 },
  { skin: 'eldertree', x: 1214, y: 400 },
  { skin: 'cherry', x: 1280, y: 511 },
  { skin: 'metallic', x: 1360, y: 198 },
  { skin: 'vinyl', x: 1450, y: 382 },
  { skin: 'sparkle', x: 1028, y: 490 },
]
</script>

<template>
  <div class="map-layer" aria-hidden="true">
    <svg viewBox="0 0 1650 810" class="scene" :class="{ overview }" focusable="false">
      <image :href="overview ? '/images/toronto-region.webp' : '/images/toronto-walk.webp'" width="1650" height="810" />
      <image v-for="pin in overview ? region : nearby" :key="pin.x"
        :href="`/images/app/markers/marker-${pin.skin}-sm.webp`"
        :x="pin.x - 23" :y="pin.y - 58" width="46" height="58" />
      <SeedWalk v-if="!overview" :route="streets" :stops="[1, 3, 5]" />
    </svg>
  </div>
  <button type="button" class="switch-view" @click="overview = !overview">
    {{ overview ? 'Follow the walk' : 'GTA overview' }}
  </button>
</template>

<style scoped>
.map-layer {
  position: absolute;
  inset: 0;
  overflow: hidden;
  pointer-events: none;
  mask-image: linear-gradient(90deg, transparent, #0001 32%, black 56%);
}
.scene {
  position: absolute;
  width: clamp(1650px, 125vw, 1980px);
  max-width: none;
  top: 50%;
  left: min(73%, 50% + 330px);
  transform: translate(-60%, -40%);
}
.overview {
  width: clamp(1100px, 100%, 1720px);
  left: 50%;
  transform: translate(-50%, -50%);
}
.switch-view {
  position: absolute;
  z-index: 1;
  top: 20px;
  right: 22px;
  min-height: 42px;
  padding: 0 17px;
  border-radius: 24px;
  background: white;
  border: 1px solid #132e1f1c;
  color: var(--foreground);
  box-shadow: 0 3px 12px #17261b16;
  font-size: 14px;
  font-weight: 600;
  cursor: pointer;
}
.switch-view:hover { background: #f2fbf4; }
@media (min-width: 768px) and (max-width: 1100px) {
  .map-layer { mask-image: linear-gradient(90deg, transparent 27%, #0001 43%, black 58%); }
  .scene:not(.overview) { width: 1400px; top: 54%; }
  .scene:not(.overview) > image:nth-child(2) { display: none; }
}
@media (max-width: 767px) {
  .map-layer { top: auto; height: 398px; mask-image: linear-gradient(transparent, black 24%); }
  .scene { width: min(1380px, 375vw); left: 50%; }
  .scene:not(.overview) > image:last-of-type { display: none; }
  .overview { width: 870px; transform: translate(-74%, -50%); }
  .switch-view { top: auto; right: 14px; bottom: 31px; }
}
</style>
