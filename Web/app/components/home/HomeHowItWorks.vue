<script setup lang="ts">
import { Footprints } from '@lucide/vue'
import HomePhone from '~/components/home/HomePhone.vue'

/**
 * The loop, in the order you play it. The distances are GameRules in
 * Meadow/Models/Seed.swift as of 0.3.0: seeds show as mysteries within
 * 500 m (discoveryRadius) and reveal for good, and can be collected, within
 * 50 m (revealRadius == collectRadius). Change them there, change them here.
 *
 * Each screen is cropped to the part that makes the step's point: the note
 * and the plant button, the question marks up close, the player that opens
 * at 50 m.
 */
const steps = [
  {
    reach: 'Where you stand',
    title: 'Plant a song',
    body: 'Pick a track from Apple Music’s catalogue, add a note if you like, and drop it where you are. It stays on that spot for seven days.',
    screen: 'plant',
    alt: 'Planting in Meadow: Sunflower by Post Malone and Swae Lee, with the note “A little sunshine for your walk.” and the Plant Seed Here button.',
    crop: 'middle',
  },
  {
    reach: 'Within 500 m',
    title: 'Follow the question marks',
    body: 'Seeds near you show up as mysteries. Rustling grass hints at more further out, and the compass points to the nearest one.',
    screen: 'mystery',
    alt: 'The Meadow map with mystery seeds: question-mark markers in different skins around your position.',
    crop: 'zoom',
  },
  {
    reach: 'Within 50 m',
    title: 'Hear it, then keep it',
    body: 'Step inside the ring and the song reveals itself for good. Collect it and it stays in your garden, even after it leaves the map.',
    screen: 'player',
    alt: 'A revealed seed playing on the Meadow map: Harvest Moon by Neil Young, with likes, pickups and distance.',
    crop: 'bottom',
  },
] as const
</script>

<template>
  <section id="how-it-works" class="how section-inner" aria-labelledby="how-title">
    <header class="how-head">
      <SectionBadge :icon="Footprints">How it works</SectionBadge>
      <h2 id="how-title">The closer you get,<br /><span>the more you hear.</span></h2>
    </header>
    <ol class="steps">
      <li v-for="(step, index) in steps" :key="step.screen" class="step">
        <div class="step-media" :class="`crop-${step.crop}`">
          <HomePhone :screen="step.screen" :alt="step.alt" sizes="(max-width: 767px) 78vw, 300px" />
        </div>
        <p class="step-reach"><span class="step-number">{{ index + 1 }}</span>{{ step.reach }}</p>
        <h3>{{ step.title }}</h3>
        <p class="step-body">{{ step.body }}</p>
      </li>
    </ol>
  </section>
</template>

<style scoped>
.how { padding-block: 120px 40px; }
.how-head { display: grid; justify-items: start; gap: 22px; margin-bottom: 52px; }
.steps { list-style: none; margin: 0; padding: 0; display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 28px; }
.step { display: grid; align-content: start; }

/*
 * The one container on the step: the screen needs a ground to rise out of.
 * Quest hero-field green (#DCF1E2) fading to paper, the app's own wash.
 */
.step-media {
  position: relative;
  height: 340px;
  overflow: hidden;
  border-radius: 28px;
  background: linear-gradient(180deg, #dcf1e2 0%, #eef6ec 60%, #f6f7f4 100%);
  display: flex;
  justify-content: center;
}
.step-media :deep(.home-phone) { width: 74%; max-width: 300px; filter: drop-shadow(0 20px 30px #0b2a1c33); }
.crop-top :deep(.home-phone) { margin-top: 34px; }
/* Planting: from the cover's lower half down to the button. */
.crop-middle :deep(.home-phone) { transform: translateY(-30%); }
/* The question marks, closer than the whole map would show them. */
.crop-zoom :deep(.home-phone) { width: 108%; max-width: 420px; transform: translateY(-14%); }
/* The player sits at the bottom of the screen, so this one shows the bottom. */
.crop-bottom { align-items: flex-end; }
.crop-bottom :deep(.home-phone) { margin-bottom: -6px; }

.step-reach {
  display: flex; align-items: center; gap: 10px;
  margin: 26px 0 0;
  font-size: 15px; font-weight: 600; color: var(--primary);
}
.step-number {
  display: grid; place-items: center;
  width: 24px; height: 24px; border-radius: 50%;
  background: #34c75924; color: var(--primary);
  font-size: 13px; font-variant-numeric: tabular-nums;
}
h3 { margin: 10px 0 0; font-size: 24px; line-height: 1.15; font-weight: 700; letter-spacing: -0.02em; }
.step-body { margin: 10px 0 0; max-width: 36ch; font-size: 15px; line-height: 1.6; color: var(--muted-foreground); }

@media (max-width: 900px) {
  .steps { grid-template-columns: 1fr; gap: 56px; max-width: 460px; }
  .step-media { height: 380px; }
}
@media (max-width: 767px) {
  .how { padding-block: 72px 24px; }
}
</style>
