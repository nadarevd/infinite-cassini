<script setup lang="ts">
import { Sprout } from '@lucide/vue'
import HomeLiveActivity from '~/components/home/HomeLiveActivity.vue'
import HomeSeedNote from '~/components/home/HomeSeedNote.vue'

/**
 * The rest of the app, named plainly: notes, auto-collect, quests, skins.
 *
 * Everything here is the app's own material: the note and replies are the
 * seed sheet drawn in HTML with an example conversation, the Lock Screen card is
 * drawn to its Figma frame, the badges are QuestBadge from Assets.xcassets
 * and the skins are markers exported from Figma Meadow/Markers. No stock or
 * generated photography.
 *
 * The quest and skin tiles loop on one clock (--loop), only while on screen
 * (useSceneLoop); reduced motion shows every badge earned and one skin.
 */
const ranks = [
  { id: 'seed', name: 'Seed' },
  { id: 'sprout', name: 'Sprout' },
  { id: 'bud', name: 'Bud' },
  { id: 'bloom', name: 'Bloom' },
  { id: 'sapling', name: 'Sapling' },
  { id: 'heartwood', name: 'Heartwood' },
  { id: 'old-grove', name: 'Old Grove' },
]
const skins = [
  { id: 'cherry', name: 'Cherry Blossom' },
  { id: 'sparkle', name: 'Sparkle' },
  { id: 'eldertree', name: 'Eldertree' },
  { id: 'vinyl', name: 'Vinyl' },
  { id: 'metallic', name: 'Metallic Gold' },
  { id: 'glossy', name: 'Glossy' },
]
const { root, running, reduced } = useSceneLoop(0.25)
</script>

<template>
  <section ref="root" class="why section-inner" :class="{ running, reduced }" aria-labelledby="why-title">
    <header class="why-head">
      <SectionBadge :icon="Sprout">Your walk</SectionBadge>
      <h2 id="why-title">Make the walk<br /><span>your own.</span></h2>
    </header>

    <div class="bento">
      <article class="tile tile-note">
        <div class="note-art">
          <HomeSeedNote />
        </div>
        <div class="tile-text">
          <h3>Every seed can <span>carry a note.</span></h3>
          <p>“Our band played its first show here.” If a song finds you at just the right moment, reply and let them know.</p>
        </div>
      </article>

      <article class="tile tile-collect">
        <div class="tile-text">
          <h3>Auto-collect while <span>you walk.</span></h3>
          <p>Turn it on for an hour or three. Meadow picks up the seeds you pass and counts them on your Lock Screen.</p>
        </div>
        <div class="lock" aria-hidden="true">
          <span class="lock-time">9:41</span>
          <HomeLiveActivity class="lock-card" :scale="0.82" />
        </div>
      </article>

      <article class="tile tile-quests">
        <div class="quests-art" aria-hidden="true">
          <ol class="ranks">
            <li v-for="(rank, index) in ranks" :key="rank.id" :style="{ '--i': index }">
              <img :src="`/images/app/badges/${rank.id}.svg`" alt="" width="112" height="112" loading="lazy" />
            </li>
          </ol>
          <div class="xp"><i /></div>
        </div>
        <div class="tile-text">
          <h3>Quests and <span>levels.</span></h3>
          <p>Daily and weekly quests earn XP. Level up to 50 and climb from Seed to Old Grove.</p>
        </div>
      </article>

      <article class="tile tile-skins">
        <div class="skins-art" aria-hidden="true">
          <div class="skin-stage">
            <img v-for="(skin, index) in skins" :key="skin.id" :src="`/images/app/markers/marker-${skin.id}-lg.webp`" alt=""
              :style="{ '--i': index }" loading="lazy" />
          </div>
          <div class="skin-names">
            <span v-for="(skin, index) in skins" :key="skin.id" :style="{ '--i': index }">{{ skin.name }}</span>
          </div>
        </div>
        <div class="tile-text">
          <h3>Skins for <span>your seeds.</span></h3>
          <p>Leave a vinyl record at the corner where you had your first date. Or a cherry blossom somewhere, just for fun.</p>
        </div>
      </article>
    </div>
  </section>
</template>

<style scoped>
.why { --loop: 9s; padding-block: 110px 40px; }
.why-head { display: grid; justify-items: start; gap: 22px; margin-bottom: 48px; }

.bento { display: grid; grid-template-columns: 1.1fr 1fr 1fr; grid-template-rows: 330px 330px; gap: 16px; }
.tile { position: relative; overflow: hidden; border-radius: 28px; background: #f0f2ec; display: flex; flex-direction: column; }
.tile-text { position: relative; z-index: 1; padding: 24px 28px 26px; display: grid; gap: 8px; }
h3 { margin: 0; font-size: 22px; line-height: 1.15; font-weight: 700; letter-spacing: -0.02em; }
h3 span { color: var(--primary); }
.tile-text p { margin: 0; max-width: 38ch; font-size: 15px; line-height: 1.55; color: var(--muted-foreground); }

.ranks img, .xp i, .skin-stage img, .skin-names span { animation-duration: var(--loop); animation-iteration-count: infinite; animation-play-state: paused; animation-fill-mode: both; }
.running .ranks img, .running .xp i, .running .skin-stage img, .running .skin-names span { animation-play-state: running; }

/* Note: the seed sheet's own note and comments, on the sheet's dark green. */
.tile-note { grid-row: 1 / 3; background: linear-gradient(180deg, #13261a, #0e130f); color: #fff; justify-content: space-between; }
.tile-note h3 span { color: #43c77a; }
.tile-note .tile-text p { color: #ffffffb3; }
.note-art { flex: 1; display: grid; place-items: center; padding: 36px 24px 0; }
.why { --play: paused; }
.why.running { --play: running; }
.reduced :deep(.replies li) { animation: none; opacity: 1; }

/* Auto-collect: a Lock Screen, its clock and the card. */
.tile-collect { grid-column: 2 / 4; display: grid; grid-template-columns: 1fr 1.05fr; background: #0e130f; color: #fff; }
.tile-collect .tile-text { align-content: end; }
.tile-collect h3 span { color: #43c77a; }
.tile-collect .tile-text p { color: #ffffffb3; }
.lock { position: relative; background: radial-gradient(120% 90% at 70% 0%, #2d4a6b 0%, #142235 55%, #0b1320 100%); display: grid; justify-items: center; align-content: center; gap: 18px; padding: 20px; }
.lock-time { font-size: 76px; font-weight: 600; letter-spacing: -0.02em; line-height: 1; color: #ffffffd0; font-variant-numeric: tabular-nums; }

/* Quests: badges earned one by one as the bar fills, then it starts over. */
.tile-quests { background: linear-gradient(180deg, #dcf1e2, #f0f2ec 75%); }
.quests-art { flex: 1; display: grid; align-content: center; gap: 18px; padding: 22px 20px 0; }
.ranks { list-style: none; margin: 0; padding: 0; display: flex; align-items: center; justify-content: center; }
.ranks li { margin-inline: -9px; }
.ranks img { display: block; width: calc(44px + var(--i) * 6px); height: auto; filter: grayscale(1) opacity(0.35); }
/*
 * One timeline for the whole ladder: badge n earns at 6 + 10n % of the loop,
 * so everything to its right is still grey, and all seven reset together.
 * (Per-badge delays drifted: a later badge was still in last loop's earned
 * state when the ladder restarted.)
 */
.ranks li:nth-child(1) img { animation-name: earn-0; }
.ranks li:nth-child(2) img { animation-name: earn-1; }
.ranks li:nth-child(3) img { animation-name: earn-2; }
.ranks li:nth-child(4) img { animation-name: earn-3; }
.ranks li:nth-child(5) img { animation-name: earn-4; }
.ranks li:nth-child(6) img { animation-name: earn-5; }
.ranks li:nth-child(7) img { animation-name: earn-6; }
@keyframes earn-0 { 0%, 6% { filter: grayscale(1) opacity(0.35); transform: scale(0.9); } 9% { filter: grayscale(0) opacity(1); transform: scale(1.18); } 13%, 90% { filter: grayscale(0) opacity(1); transform: scale(1); } 96%, 100% { filter: grayscale(1) opacity(0.35); transform: scale(0.9); } }
@keyframes earn-1 { 0%, 16% { filter: grayscale(1) opacity(0.35); transform: scale(0.9); } 19% { filter: grayscale(0) opacity(1); transform: scale(1.18); } 23%, 90% { filter: grayscale(0) opacity(1); transform: scale(1); } 96%, 100% { filter: grayscale(1) opacity(0.35); transform: scale(0.9); } }
@keyframes earn-2 { 0%, 26% { filter: grayscale(1) opacity(0.35); transform: scale(0.9); } 29% { filter: grayscale(0) opacity(1); transform: scale(1.18); } 33%, 90% { filter: grayscale(0) opacity(1); transform: scale(1); } 96%, 100% { filter: grayscale(1) opacity(0.35); transform: scale(0.9); } }
@keyframes earn-3 { 0%, 36% { filter: grayscale(1) opacity(0.35); transform: scale(0.9); } 39% { filter: grayscale(0) opacity(1); transform: scale(1.18); } 43%, 90% { filter: grayscale(0) opacity(1); transform: scale(1); } 96%, 100% { filter: grayscale(1) opacity(0.35); transform: scale(0.9); } }
@keyframes earn-4 { 0%, 46% { filter: grayscale(1) opacity(0.35); transform: scale(0.9); } 49% { filter: grayscale(0) opacity(1); transform: scale(1.18); } 53%, 90% { filter: grayscale(0) opacity(1); transform: scale(1); } 96%, 100% { filter: grayscale(1) opacity(0.35); transform: scale(0.9); } }
@keyframes earn-5 { 0%, 56% { filter: grayscale(1) opacity(0.35); transform: scale(0.9); } 59% { filter: grayscale(0) opacity(1); transform: scale(1.18); } 63%, 90% { filter: grayscale(0) opacity(1); transform: scale(1); } 96%, 100% { filter: grayscale(1) opacity(0.35); transform: scale(0.9); } }
@keyframes earn-6 { 0%, 66% { filter: grayscale(1) opacity(0.35); transform: scale(0.9); } 69% { filter: grayscale(0) opacity(1); transform: scale(1.18); } 73%, 90% { filter: grayscale(0) opacity(1); transform: scale(1); } 96%, 100% { filter: grayscale(1) opacity(0.35); transform: scale(0.9); } }
.xp { justify-self: center; width: 70%; height: 6px; border-radius: 3px; background: #e2e4df; overflow: hidden; }
.xp i { display: block; height: 100%; width: 100%; background: #34c759; transform-origin: left; animation-name: xp; animation-timing-function: linear; }
@keyframes xp { 0%, 6% { transform: scaleX(0); } 69%, 90% { transform: scaleX(1); } 96%, 100% { transform: scaleX(0); } }

/* Skins: one seed, six skins, each with its name. */
.tile-skins { background: linear-gradient(180deg, #e7efe4, #f0f2ec 70%); }
.skins-art { flex: 1; display: grid; justify-items: center; align-content: center; gap: 10px; padding-top: 22px; }
.skin-stage { position: relative; width: 110px; height: 140px; }
.skin-stage img { position: absolute; left: 50%; bottom: 0; width: 100%; height: auto; translate: -50% 0; transform-origin: 50% 100%; opacity: 0; filter: drop-shadow(0 12px 16px #0b2a1c33); animation-name: skin; animation-delay: calc(var(--loop) * var(--i) / 6); }
@keyframes skin { 0% { opacity: 0; transform: scale(0.7); } 2% { opacity: 1; transform: scale(1.06); } 4%, 15% { opacity: 1; transform: scale(1); } 17%, 100% { opacity: 0; transform: scale(0.9); } }
.skin-names { position: relative; height: 20px; width: 100%; }
.skin-names span { position: absolute; inset: 0; text-align: center; font-size: 14px; font-weight: 600; color: var(--primary); opacity: 0; animation-name: skin-name; animation-delay: calc(var(--loop) * var(--i) / 6); }
@keyframes skin-name { 0% { opacity: 0; } 2%, 15% { opacity: 1; } 17%, 100% { opacity: 0; } }

/* Reduced motion: all badges earned, the first skin shown. */
.reduced .ranks img, .reduced .xp i, .reduced .skin-stage img, .reduced .skin-names span { animation: none; }
.reduced .ranks img { filter: none; }
.reduced .skin-stage img:first-child, .reduced .skin-names span:first-child { opacity: 1; }

@media (max-width: 960px) {
  .bento { grid-template-columns: 1fr 1fr; grid-template-rows: auto; }
  .tile-note { grid-row: auto; grid-column: 1 / -1; }
  .tile-collect { grid-column: 1 / -1; min-height: 330px; }
  .tile-quests, .tile-skins { min-height: 330px; }
}
@media (max-width: 767px) {
  .why { padding-block: 72px 24px; }
  .bento { grid-template-columns: 1fr; }
  .tile-collect { grid-template-columns: 1fr; }
  .lock { order: -1; min-height: 280px; }
  .tile-text { padding: 22px 22px 24px; }
}
</style>
