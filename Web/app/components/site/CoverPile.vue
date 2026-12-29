<script setup lang="ts">
/**
 * Collecting has no limit, so here is a heap of songs that never fills up.
 * The covers fall in when the page opens.
 */
import { ALBUMS } from '~/site/albums'

interface Spot { x: number; y: number; r: number }
/** Places in the heap, in cover widths: across from the middle, up from the ground. */
const row = (n: number, step: number, y: number, tilt: number[]): Spot[] =>
  Array.from({ length: n }, (_, i) => ({ x: +((i - (n - 1) / 2) * step).toFixed(2), y: y + (i % 3) * 0.05, r: tilt[i % tilt.length]! }))
const HEAP = [
  ...row(11, 0.94, -0.36, [-8, 5, 12, -4, 7]),
  ...row(9, 0.92, 0.18, [6, -11, 3, 9, -5]),
  ...row(5, 0.9, 0.66, [-7, 10, -3, 13, -9]),
]
const art = (i: number) => ALBUMS[i % ALBUMS.length]!.art.replaceAll('{s}', '400')

const place = (s: Spot) => ({ '--x': s.x, '--y': s.y, '--r': `${s.r}deg` })
</script>

<template>
  <div class="collect">
    <div class="ask">
      <AppStoreBadge :height="52" />
    </div>
    <div class="pile" aria-hidden="true">
      <img v-for="(s, i) in HEAP" :key="i" :src="art(i)" alt="" width="400" height="400" decoding="async"
        :style="{ ...place(s), '--d': `${120 + i * 45}ms` }">
    </div>
  </div>
</template>

<style scoped>
.ask { position: relative; z-index: 2; display: flex; flex-wrap: wrap; justify-content: center; align-items: center; gap: 14px 22px; margin: 28px 24px 0; }
.pile { --c: clamp(118px, 13vw, 250px); position: relative; height: calc(var(--c) * 2.36); margin-top: 8px; }
.pile img {
  position: absolute; left: calc(50% + var(--c) * (var(--x) - 0.5)); bottom: calc(var(--c) * var(--y)); width: var(--c); height: var(--c); max-width: none;
  transform: rotate(var(--r)); border-radius: 3px; background: #0a5a2b; box-shadow: 0 6px 18px rgb(0 34 15 / 0.35);
  animation: fall 640ms var(--d, 0ms) cubic-bezier(0.5, 0, 0.7, 1) backwards;
}
@keyframes fall {
  0% { transform: translateY(-90vh) rotate(calc(var(--r) * -3)); }
  62% { transform: translateY(0) rotate(calc(var(--r) * 1.5)); animation-timing-function: ease-out; }
  80% { transform: translateY(-9%) rotate(var(--r)); animation-timing-function: ease-in; }
  100% { transform: rotate(var(--r)); }
}
@media (prefers-reduced-motion: reduce) { .pile img { animation: none; } }
</style>
