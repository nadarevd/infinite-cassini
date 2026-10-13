<script setup lang="ts">
import { MapPin } from '@lucide/vue'
import HomeSeedPin from '~/components/home/HomeSeedPin.vue'
import HomeLiveActivity from '~/components/home/HomeLiveActivity.vue'

/**
 * What Meadow is like to use, told with the app's own material: the two
 * photographs it ships with (OnboardingHero, PaywallBackground), the
 * auto-collect Lock Screen card, the quest rank badges from Assets.xcassets
 * (QuestBadge, Seed to Old Grove), and markers in the 0.3.0 skins.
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
</script>

<template>
  <section class="why section-inner" aria-labelledby="why-title">
    <header class="why-head">
      <SectionBadge :icon="MapPin">Made for walking</SectionBadge>
      <h2 id="why-title">Music with<br /><span>an address.</span></h2>
    </header>

    <div class="bento">
      <article class="tile tile-street">
        <img src="/images/app/photo-street-853.webp" srcset="/images/app/photo-street-480.webp 480w, /images/app/photo-street-853.webp 853w"
          sizes="(max-width: 767px) 92vw, 400px" width="853" height="1844" loading="lazy" decoding="async"
          alt="A Toronto sidewalk in late sun, with a streetcar passing and a Meadow seed marker standing on the pavement." />
        <div class="tile-text on-photo">
          <h3>Left on the way <span>somewhere.</span></h3>
          <p>Every seed marks a spot someone really stood. The note says why they chose it there.</p>
        </div>
      </article>

      <article class="tile tile-collect">
        <div class="tile-text">
          <h3>Pocket it and <span>keep walking.</span></h3>
          <p>Turn on auto-collect for an hour or three. Meadow picks up the seeds you pass and counts them on your Lock Screen.</p>
        </div>
        <div class="collect-art">
          <img src="/images/app/photo-subway-853.webp" srcset="/images/app/photo-subway-480.webp 480w, /images/app/photo-subway-853.webp 853w"
            sizes="(max-width: 767px) 92vw, 360px" width="853" height="1516" loading="lazy" decoding="async"
            alt="A woman smiling at her phone on a Toronto subway platform." />
          <HomeLiveActivity class="collect-card" :scale="0.82" />
        </div>
      </article>

      <article class="tile tile-quests">
        <ol class="ranks" aria-label="Quest ranks, lowest to highest">
          <li v-for="(rank, index) in ranks" :key="rank.id" :style="{ '--i': index }">
            <img :src="`/images/app/badges/${rank.id}.svg`" :alt="rank.name" width="112" height="112" loading="lazy" />
          </li>
        </ol>
        <div class="tile-text">
          <h3>Quests for <span>every walk.</span></h3>
          <p>Daily and weekly quests earn XP. Level up to 50 and climb from Seed to Old Grove.</p>
        </div>
      </article>

      <article class="tile tile-skins">
        <div class="skins" aria-hidden="true">
          <HomeSeedPin art="/images/crazyform.webp" skin="matte" :size="66" />
          <HomeSeedPin art="/images/lovemaze.webp" skin="glossy" :size="84" />
          <HomeSeedPin art="/images/nightjob.webp" skin="gold" :size="66" />
          <HomeSeedPin art="/images/seaofcloud.webp" skin="cherry" :size="58" />
        </div>
        <div class="tile-text">
          <h3>Your seeds, <span>your skin.</span></h3>
          <p>Matte, Glossy, Metallic Gold, Cherry Blossom, Vinyl and more. Pick one in Edit Profile and your seeds wear it on the map.</p>
        </div>
      </article>
    </div>
  </section>
</template>

<style scoped>
.why { padding-block: 110px 40px; }
.why-head { display: grid; justify-items: start; gap: 22px; margin-bottom: 48px; }

.bento {
  display: grid;
  grid-template-columns: 1.1fr 1fr 1fr;
  grid-template-rows: 330px 330px;
  gap: 16px;
}
/* Tiles are photographs or pieces of the app; the radius is the app's card corner scaled up. */
.tile { position: relative; overflow: hidden; border-radius: 28px; background: #f0f2ec; }
.tile-text { position: relative; z-index: 1; padding: 26px 28px; display: grid; gap: 8px; }
h3 { margin: 0; font-size: 22px; line-height: 1.15; font-weight: 700; letter-spacing: -0.02em; }
h3 span { color: var(--primary); }
.tile-text p { margin: 0; max-width: 38ch; font-size: 15px; line-height: 1.55; color: var(--muted-foreground); }

/* A: the street, full height. Text sits on a paper fade, not a box. */
.tile-street { grid-row: 1 / 3; display: flex; flex-direction: column; justify-content: flex-end; }
.tile-street img { position: absolute; inset: 0; width: 100%; height: 100%; object-fit: cover; object-position: center 30%; }
.tile-street::after {
  content: ''; position: absolute; left: 0; right: 0; bottom: 0; height: 40%;
  background: linear-gradient(180deg, transparent, #fcfaf6e0 50%, #fcfaf6);
}

/* B: auto-collect, the Lock Screen card over the platform photo. */
.tile-collect { grid-column: 2 / 4; display: grid; grid-template-columns: 1fr 1.05fr; background: #0e130f; color: #fff; }
.tile-collect .tile-text { align-content: end; }
.tile-collect h3 span { color: #43c77a; }
.tile-collect .tile-text p { color: #ffffffb3; }
.collect-art { position: relative; overflow: hidden; }
.collect-art img { position: absolute; inset: 0; width: 100%; height: 100%; object-fit: cover; object-position: center 35%; }
.collect-art::before {
  content: ''; position: absolute; inset: 0; z-index: 1;
  background: linear-gradient(90deg, #0e130f 0%, #0e130f00 35%);
}
.collect-card { position: absolute; z-index: 2; left: 50%; bottom: 26px; transform: translateX(-56%); }

/* C: the rank ladder, Seed to Old Grove, rising left to right. */
.tile-quests { display: flex; flex-direction: column; justify-content: space-between; background: linear-gradient(180deg, #dcf1e2, #f0f2ec 75%); }
.ranks { flex: 1; list-style: none; margin: 0; padding: 24px 20px 0; display: flex; align-items: center; justify-content: center; }
.ranks li { margin-inline: -9px; }
.ranks img { display: block; width: calc(44px + var(--i) * 6px); height: auto; filter: drop-shadow(0 6px 10px #0b2a1c26); }

/* D: skins, as markers standing on the tile. */
.tile-skins { display: flex; flex-direction: column; justify-content: space-between; background: linear-gradient(180deg, #e7efe4, #f0f2ec 70%); }
.skins { flex: 1; display: flex; justify-content: center; align-items: center; gap: 10px; padding: 24px 20px 0; }

@media (max-width: 960px) {
  .bento { grid-template-columns: 1fr 1fr; grid-template-rows: auto; }
  .tile-street { grid-row: auto; grid-column: 1 / -1; height: 460px; }
  .tile-collect { grid-column: 1 / -1; min-height: 330px; }
}
@media (max-width: 767px) {
  .why { padding-block: 72px 24px; }
  .bento { grid-template-columns: 1fr; }
  .tile-street { height: 520px; }
  .tile-collect { grid-template-columns: 1fr; }
  .collect-art { height: 300px; order: -1; }
  .collect-art::before { background: linear-gradient(0deg, #0e130f 0%, #0e130f00 40%); }
  .collect-card { transform: translateX(-50%); }
  .tile-text { padding: 22px 22px 24px; }
}
</style>
