<script setup lang="ts">
/**
 * The seven ranks, at the levels the app gives them (RankTier in
 * QuestRules.swift). They light up one after another when first seen.
 */
const RANKS = [
  { id: 'seed', name: 'Seed', level: 5 },
  { id: 'sprout', name: 'Sprout', level: 10 },
  { id: 'bud', name: 'Bud', level: 15 },
  { id: 'bloom', name: 'Bloom', level: 20 },
  { id: 'sapling', name: 'Sapling', level: 30 },
  { id: 'heartwood', name: 'Heartwood', level: 40 },
  { id: 'old-grove', name: 'Old Grove', level: 50 },
]
const { root, running, reduced } = useSceneLoop(0.4)
const seen = ref(false)
watch(running, (on) => { if (on) seen.value = true })
</script>

<template>
  <ol ref="root" class="ladder" :class="{ seen: seen || reduced }">
    <li v-for="(rank, i) in RANKS" :key="rank.id" :style="{ '--i': i }">
      <img :src="`/images/app/badges/${rank.id}.svg`" alt="" width="112" height="112" loading="lazy">
      <strong>{{ rank.name }}</strong>
      <span>Level {{ rank.level }}</span>
    </li>
  </ol>
</template>

<style scoped>
.ladder { position: relative; display: grid; grid-template-columns: repeat(7, 1fr); gap: 6px; list-style: none; margin: 40px 0 0; padding: 0; text-align: center; }
/* The climb: one line behind the badges that fills as they light. */
.ladder::before, .ladder::after { content: ''; position: absolute; left: 7%; top: 38px; width: 86%; height: 6px; border-radius: 3px; background: rgb(255 255 255 / 0.14); }
.ladder::after { background: linear-gradient(90deg, #4ddb80, #ffc94d); transform: scaleX(0); transform-origin: left; transition: transform 2s cubic-bezier(0.3, 0, 0.3, 1) 200ms; }
.seen.ladder::after { transform: none; }
li { position: relative; z-index: 1; display: grid; justify-items: center; opacity: 0.35; filter: saturate(0.2); transform: scale(0.8); transition: 520ms cubic-bezier(0.3, 1.5, 0.5, 1) calc(200ms + var(--i) * 260ms); }
.seen li { opacity: 1; filter: none; transform: none; }
img { width: min(80px, 100%); height: auto; }
strong { margin-top: 8px; font-size: 14px; }
li span { font-size: 13px; color: rgb(255 255 255 / 0.7); }
@media (max-width: 720px) {
  .ladder { grid-template-columns: repeat(4, 1fr); row-gap: 22px; }
  .ladder::before, .ladder::after { display: none; }
}
@media (prefers-reduced-motion: reduce) { li, .ladder::after { transition: none; } }
</style>
