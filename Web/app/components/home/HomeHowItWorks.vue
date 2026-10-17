<script setup lang="ts">
import { Footprints } from '@lucide/vue'

/**
 * The loop, in the order you play it, each step a short scene rather than a
 * whole screenshot. The scenes are built from pieces of the real app: map
 * crops from simulator captures of the demo world (the same view with its
 * seeds still mysteries and after they reveal), the plant sheet's lower half,
 * the player panel, and markers exported from Figma Meadow/Markers.
 *
 * The distances are GameRules in Meadow/Models/Seed.swift as of 0.3.0:
 * mysteries within 500 m (discoveryRadius), revealed for good and collectable
 * within 50 m (revealRadius == collectRadius).
 *
 * One clock: every animation runs on --loop and only while the section is on
 * screen (useSceneLoop). Reduced motion shows each scene's finished frame.
 *
 * Overlay positions are percentages of the 800×929 map crop, so they stay on
 * the seeds they point at at any size. You stand at (50%, 60.3%).
 */
const steps = [
  {
    key: 'plant',
    reach: 'Where you stand',
    title: 'Plant a song',
    body: 'Pick a track from Apple Music’s catalogue, add a note if you like, and drop it where you are. It stays on that spot for 5 days on a free account, or 30 days with Meadow+, which everyone in the beta has.',
    label: 'Planting in Meadow: the sheet for Sunflower by Post Malone and Swae Lee with the note “A little sunshine for your walk.”, then your seed appearing on the map where you stand.',
  },
  {
    key: 'find',
    reach: 'Within 500 m',
    title: 'Follow the question marks',
    body: 'Seeds near you show up as mysteries. Rustling grass hints at more further out, and the compass points to the nearest one.',
    label: 'The Meadow map around you with mystery seeds, question marks in different skins, lighting up as your range reaches them.',
  },
  {
    key: 'hear',
    reach: 'Within 50 m',
    title: 'Hear it, then keep it',
    body: 'Step inside the ring and the song reveals itself for good. Collect it and it stays in your garden, even after it leaves the map.',
    label: 'Walking up to a mystery seed: it reveals its album cover, and the player opens with Harvest Moon by Neil Young.',
  },
] as const

const { root, running, reduced } = useSceneLoop(0.3)
</script>

<template>
  <section id="how-it-works" ref="root" class="how section-inner" :class="{ running, reduced }" aria-labelledby="how-title">
    <header class="how-head">
      <SectionBadge :icon="Footprints">How it works</SectionBadge>
      <h2 id="how-title">The closer you get,<br /><span>the more you hear.</span></h2>
    </header>
    <ol class="steps">
      <li v-for="(step, index) in steps" :key="step.key" class="step">
        <div class="scene" :class="`scene-${step.key}`" role="img" :aria-label="step.label">
          <div class="map">
            <img class="map-img" :src="step.key === 'plant' ? '/images/app/scene/map-revealed.webp' : '/images/app/scene/map-mystery.webp'"
              alt="" width="800" height="929" loading="lazy" decoding="async" />

            <template v-if="step.key === 'plant'">
              <img class="planted" src="/images/app/markers/marker-state-yours-sm.webp" alt="" loading="lazy" />
            </template>

            <template v-if="step.key === 'find'">
              <span class="sweep" />
              <span class="halo h1" /><span class="halo h2" /><span class="halo h3" /><span class="halo h4" />
            </template>

            <template v-if="step.key === 'hear'">
              <span class="reach" />
              <img class="map-img revealed" src="/images/app/scene/map-revealed.webp" alt="" width="800" height="929" loading="lazy" decoding="async" />
            </template>
          </div>

          <img v-if="step.key === 'plant'" class="sheet plant-card" src="/images/app/scene/plant-card.webp" alt="" width="600" height="607" loading="lazy" />
          <img v-if="step.key === 'hear'" class="sheet player" src="/images/app/scene/player-panel.webp" alt="" width="600" height="303" loading="lazy" />
        </div>
        <p class="step-reach"><span class="step-number">{{ index + 1 }}</span>{{ step.reach }}</p>
        <h3>{{ step.title }}</h3>
        <p class="step-body">{{ step.body }}</p>
      </li>
    </ol>
  </section>
</template>

<style scoped>
.how { --loop: 7s; padding-block: 110px 40px; }
.how-head { display: grid; justify-items: start; gap: 22px; margin-bottom: 52px; }
.steps { list-style: none; margin: 0; padding: 0; display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 28px; }
.step { display: grid; align-content: start; }

.scene {
  position: relative;
  height: 360px;
  overflow: hidden;
  border-radius: 28px;
  background: #22304a;
  isolation: isolate;
}
/* The map keeps its own aspect so overlays stay pinned to its seeds. */
.map { position: absolute; left: 50%; top: 50%; width: 125%; aspect-ratio: 800 / 929; transform: translate(-50%, -60.3%); }
.map-img { position: absolute; inset: 0; width: 100%; height: 100%; display: block; }

.scene * { animation-duration: var(--loop); animation-iteration-count: infinite; animation-play-state: paused; animation-fill-mode: both; }
.running .scene * { animation-play-state: running; }

/* 1 · Plant: the sheet rises, the button is pressed, it drops away and your seed sprouts. */
.sheet { position: absolute; left: 6%; width: 88%; height: auto; bottom: 0; border-radius: 22px 22px 0 0; box-shadow: 0 -10px 30px #00000055; }
.plant-card { animation-name: sheet-plant; }
@keyframes sheet-plant {
  0%, 6% { transform: translateY(105%); }
  16%, 44% { transform: translateY(0); }
  40% { filter: none; }
  42% { filter: brightness(1.15); }
  56%, 100% { transform: translateY(105%); }
}
.planted { position: absolute; left: 50%; top: 60.3%; width: 15%; transform-origin: 50% 100%; translate: -50% -100%; animation-name: sprout-loop; animation-timing-function: cubic-bezier(0.34, 1.56, 0.64, 1); }
@keyframes sprout-loop {
  0%, 56% { transform: scale(0); opacity: 0; }
  66%, 94% { transform: scale(1); opacity: 1; }
  100% { transform: scale(1); opacity: 0; }
}

/* 2 · Find: your range sweeps out and each question mark lights as it is reached. */
.sweep { position: absolute; left: 50%; top: 60.3%; width: 10%; aspect-ratio: 1; border-radius: 50%; translate: -50% -50%; border: 2px solid #5ac8fa; background: #5ac8fa14; animation-name: sweep; animation-timing-function: cubic-bezier(0.2, 0.7, 0.3, 1); }
@keyframes sweep { 0% { transform: scale(0.4); opacity: 0; } 8% { opacity: 1; } 60% { transform: scale(14); opacity: 0.5; } 75%, 100% { transform: scale(16); opacity: 0; } }
.halo { position: absolute; width: 14%; aspect-ratio: 1; border-radius: 50%; translate: -50% -50%; border: 3px solid #ffd96a; box-shadow: 0 0 22px #ffd96a; opacity: 0; animation-name: halo; }
.h1 { left: 77%; top: 35%; animation-delay: calc(var(--loop) * -0.82); }
.h2 { left: 9.5%; top: 44.5%; animation-delay: calc(var(--loop) * -0.8); }
.h3 { left: 18.5%; top: 17.5%; animation-delay: calc(var(--loop) * -0.74); }
.h4 { left: 32%; top: 98%; animation-delay: calc(var(--loop) * -0.7); }
@keyframes halo { 0%, 10% { opacity: 0; transform: scale(0.6); } 16% { opacity: 1; transform: scale(1.15); } 40% { opacity: 0.8; transform: scale(1); } 52%, 100% { opacity: 0; } }

/* 3 · Hear: your ring reaches the pink seed, it reveals in place, the player opens. */
.reach { position: absolute; left: 50%; top: 60.3%; width: 33%; aspect-ratio: 1; border-radius: 50%; translate: -50% -50%; border: 2px dashed #ffffffb0; animation-name: reach; }
@keyframes reach { 0%, 6% { transform: scale(1); opacity: 0; } 12% { opacity: 1; } 36% { transform: scale(1.75); opacity: 1; } 46%, 100% { transform: scale(1.75); opacity: 0; } }
.revealed { clip-path: circle(0% at 77% 35%); animation-name: reveal; animation-timing-function: cubic-bezier(0.2, 0.8, 0.2, 1); }
@keyframes reveal { 0%, 34% { clip-path: circle(0% at 77% 35%); } 44%, 92% { clip-path: circle(9% at 77% 35%); } 100% { clip-path: circle(0% at 77% 35%); } }
/* The panel's own glass corner is in the image; no frame of our own. */
.player { left: 4%; width: 92%; bottom: 12px; border-radius: 0; box-shadow: none; filter: drop-shadow(0 8px 18px #00000040); animation-name: player; }
@keyframes player { 0%, 46% { transform: translateY(130%); } 56%, 90% { transform: translateY(0); } 100% { transform: translateY(130%); } }

/* Reduced motion: each scene's finished frame. */
.reduced .scene * { animation: none !important; }
.reduced .plant-card { transform: translateY(0); }
.reduced .planted { display: none; }
.reduced .halo { opacity: 1; }
.reduced .revealed { clip-path: circle(9% at 77% 35%); }

.step-reach { display: flex; align-items: center; gap: 10px; margin: 26px 0 0; font-size: 15px; font-weight: 600; color: var(--primary); }
.step-number { display: grid; place-items: center; width: 24px; height: 24px; border-radius: 50%; background: #34c75924; color: var(--primary); font-size: 13px; font-variant-numeric: tabular-nums; }
h3 { margin: 10px 0 0; font-size: 24px; line-height: 1.15; font-weight: 700; letter-spacing: -0.02em; }
.step-body { margin: 10px 0 0; max-width: 36ch; font-size: 15px; line-height: 1.6; color: var(--muted-foreground); }

@media (max-width: 900px) {
  .steps { grid-template-columns: 1fr; gap: 56px; max-width: 460px; }
  .scene { height: 380px; }
}
@media (max-width: 767px) { .how { padding-block: 72px 24px; } }
</style>
