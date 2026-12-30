<script setup lang="ts">
/**
 * Marker skins, planted in a row. Names and how each is had come from the
 * app's MarkerSkins.json and QuestRules.skinBySlot. They drop in one after
 * another the first time the row is seen, then stay put.
 */
// `foot` and `under` say where the seed's foot is in its picture (% across, px up).
const SKINS = [
  { id: 'glossy', name: 'Glossy', how: 'Free for everyone', h: 272, foot: 49, under: 0 },
  { id: 'sparkle', name: 'Sparkle', how: 'Plant in 10 neighbourhoods', h: 288, foot: 53, under: 8 },
  { id: 'cherry', name: 'Cherry Blossom', how: 'Reach level 50', h: 297, foot: 55, under: 0 },
  { id: 'vinyl', name: 'Vinyl', how: 'Limited edition', h: 297, foot: 50, under: 0 },
  { id: 'eldertree', name: 'Eldertree', how: 'Plant 25 seeds', h: 318, foot: 60, under: 0 },
  { id: 'metallic', name: 'Metallic Gold', how: 'Part of Meadow+', h: 278, foot: 50, under: 6 },
  { id: 'matte', name: 'Matte', how: 'Free for everyone', h: 274, foot: 50, under: 0 },
]
const { root, running } = useSceneLoop(0.3)
// Without scripts, or with reduced motion, the row is simply there.
const waiting = ref(false)
const planting = ref(false)
onMounted(() => { waiting.value = !matchMedia('(prefers-reduced-motion: reduce)').matches })
watch(running, (on) => {
  if (on && waiting.value) { waiting.value = false; planting.value = true }
})
</script>

<template>
  <div ref="root">
    <ul class="row" :class="{ waiting, planting }" tabindex="0" aria-label="Seed skins">
      <li v-for="(s, i) in SKINS" :key="s.id" :style="{ '--i': i }">
        <div class="spot" :style="{ '--foot': `${s.foot}%`, '--under': s.under }">
          <img loading="lazy" :src="`/images/app/markers/marker-${s.id}-lg.webp`" alt="" :style="{ '--h': s.h }">
        </div>
        <strong>{{ s.name }}</strong>
        <span>{{ s.how }}</span>
      </li>
    </ul>
    <p class="rest">And five more in the app.</p>
  </div>
</template>

<style scoped>
.row { display: grid; grid-template-columns: repeat(7, minmax(0, 1fr)); gap: 12px; list-style: none; margin: clamp(48px, 6vw, 84px) 0 0; padding: 0; text-align: center; }
.row:focus-visible { outline: 3px solid #0a9c41; outline-offset: 8px; border-radius: 8px; }
li { display: grid; justify-items: center; align-content: start; }
.spot { position: relative; height: 190px; display: flex; align-items: flex-end; margin-bottom: 26px; }
/* The seed's foot touches the ground here. */
.spot::after { content: ''; position: absolute; left: var(--foot); bottom: -6px; width: 58px; height: 12px; margin-left: -29px; border-radius: 50%; background: radial-gradient(closest-side, rgb(0 45 20 / 0.32), transparent); }
.spot img { position: relative; z-index: 1; display: block; height: calc(var(--h) * 0.58px); width: auto; max-width: none; margin-bottom: calc(var(--under) * -0.58px); transform-origin: var(--foot) 100%; transition: transform 420ms cubic-bezier(0.3, 1.7, 0.5, 1); }
@media (hover: hover) { li:hover .spot img { transform: rotate(-5deg) scale(1.05); } }
.waiting .spot { opacity: 0; }
.planting .spot::after { animation: ground 620ms calc(var(--i) * 110ms) ease-out backwards; }
.planting .spot img { animation: drop 720ms calc(var(--i) * 110ms) cubic-bezier(0.3, 0.9, 0.4, 1) backwards; }
@keyframes drop {
  0% { transform: translateY(-150px); opacity: 0; }
  50% { transform: scale(1.07, 0.9); opacity: 1; }
  74% { transform: scale(0.98, 1.03); }
  100% { transform: none; }
}
@keyframes ground { from { transform: scale(0.2); opacity: 0; } }
strong { font-size: 17px; letter-spacing: -0.01em; }
span { margin-top: 3px; font-size: 15px; line-height: 1.35; color: #40594a; text-wrap: balance; }
.rest { margin: 40px 0 0; text-align: center; font-size: 16px; color: #40594a; }
@media (max-width: 1000px) {
  .row { grid-template-columns: none; grid-auto-flow: column; grid-auto-columns: 150px; overflow-x: auto; margin-inline: -24px; padding: 12px 24px; scrollbar-width: none; }
}
@media (prefers-reduced-motion: reduce) { .spot img { transition: none; } }
</style>
