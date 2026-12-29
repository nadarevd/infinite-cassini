<script setup lang="ts">
/**
 * The home page: the App Store art's green, type and album carousel, real 3D
 * phones running the app, playable records, then the walk in the footer.
 */
import { ArrowDown, Check, Copy } from '@lucide/vue'
import SongRing from '~/components/SongRing.vue'
import CoverFlow from '~/components/site/CoverFlow.vue'
import QuestLadder from '~/components/site/QuestLadder.vue'
import SongPath from '~/components/site/SongPath.vue'
import SkinRack from '~/components/site/SkinRack.vue'
import { ALBUMS } from '~/site/albums'
import PhoneStage, { type StagePhone } from '~/components/site/PhoneStage.vue'

import { CTA_URL } from '~/utils/appStore'
import { logBetaEvent, readBetaAttribution, type BetaAttribution } from '~/utils/betaAttribution'

useMeadowSeo({ title: 'Meadow', description: 'Plant a song in a place that means something to you. Walk to the songs people leave nearby. No charts, no algorithms, just people sharing music on Meadow.' })

/**
 * Structured data, so a search result for "plantasong" says Meadow.
 *
 * The domain and the product have different names, which is the one thing
 * search engines cannot infer. WebSite.alternateName ties the two together;
 * MobileApplication states what Meadow is. One @graph, linked by @id, so the
 * publisher is stated once.
 *
 * No offers: the app itself is free (Meadow+ is an in-app subscription), and
 * installUrl is the App Store listing (CTA_URL). The free offer is stated so
 * search engines can show "Free"; Meadow+ is an in-app subscription and is
 * not listed as an offer. No rating until the App Store shows one.
 * The FAQPage lives on /resources, where the questions are.
 */
const homeUrl = `${SITE_URL}/`
const organizationId = `${SITE_URL}/#organization`
useHead({
  script: [
    {
      type: 'application/ld+json',
      innerHTML: JSON.stringify({
        '@context': 'https://schema.org',
        '@graph': [
          {
            '@type': 'Organization',
            '@id': organizationId,
            name: 'Meadow',
            url: homeUrl,
            logo: `${SITE_URL}/apple-touch-icon.png`,
            email: 'support@plantasong.com',
          },
          {
            '@type': 'WebSite',
            '@id': `${SITE_URL}/#website`,
            name: 'Meadow',
            alternateName: 'Plant a Song',
            url: homeUrl,
            inLanguage: 'en-US',
            publisher: { '@id': organizationId },
          },
          {
            '@type': 'MobileApplication',
            '@id': `${SITE_URL}/#app`,
            name: 'Meadow',
            applicationCategory: 'MusicApplication',
            operatingSystem: 'iOS 26.2 or later',
            url: homeUrl,
            image: `${SITE_URL}${DEFAULT_OG_IMAGE}`,
            description: 'Leave a song in a real place. Walk nearby to discover what someone else left behind, and collect it for good.',
            installUrl: CTA_URL,
            downloadUrl: CTA_URL,
            datePublished: '2026-12-15',
            softwareVersion: '1.2.4',
            offers: { '@type': 'Offer', price: '0', priceCurrency: 'USD' },
            publisher: { '@id': organizationId },
          },
        ],
      }),
    },
  ],
})

/*
 * Invite links from the app now point here (/?ref=CODE&utm_…) instead of
 * /download. Read them the same way /download does: from the address bar once Nuxt
 * is ready, logged with logBetaEvent. Only a visit that carries a tag or an
 * invite code is counted, so plain home page traffic sends nothing.
 */
const api = useRuntimeConfig().public.meadowApi
const attribution = ref<BetaAttribution | null>(null)
onNuxtReady(() => {
  const a = readBetaAttribution(Object.fromEntries(new URLSearchParams(window.location.search)))
  if (Object.values(a).some(Boolean)) {
    attribution.value = a
    logBetaEvent(api, 'visit', a)
  }
})
const copyStatus = ref('')
async function copyCode() {
  const code = attribution.value?.ref
  if (!code) return
  try {
    await navigator.clipboard.writeText(code)
    copyStatus.value = 'Copied'
  } catch {
    copyStatus.value = 'Select the code to copy it'
  }
  setTimeout(() => { copyStatus.value = '' }, 2500)
}


const BACK = Math.PI
const hero: StagePhone[] = [
  { screen: 'playing', from: { ry: BACK, z: -4 }, pose: { ry: 0, rx: 0 }, delay: 0.5 },
]

const pick = (title: string) => ALBUMS.find(a => a.title === title) ?? ALBUMS[0]!
const mapSong = pick('Graduation')
const trioSong = pick('ARIRANG')

function toStory() {
  const calm = window.matchMedia('(prefers-reduced-motion: reduce)').matches
  document.getElementById('story')?.scrollIntoView({ behavior: calm ? 'auto' : 'smooth' })
}

/** On a phone the outer two run off the edges, so the middle one stays readable. */
const narrow = ref(false)
onMounted(() => { narrow.value = window.matchMedia('(max-width: 860px)').matches })

const trio: StagePhone[] = [
  { screen: 'feed', from: { x: -1.5, z: -7, ry: -1.5 }, pose: { x: -8.4, z: -2, ry: 0.5 }, delay: 0.15 },
  { screen: 'playing', from: { ry: BACK, z: -2 }, pose: { ry: 0, z: 1 }, delay: 0 },
  { screen: 'garden', from: { x: 1.5, z: -7, ry: 1.5 }, pose: { x: 8.4, z: -2, ry: -0.5 }, delay: 0.15 },
]

const quests: StagePhone[] = [
  { screen: 'quests', from: { ry: BACK, rx: 0 }, pose: { ry: -0.3, rx: 0.05, rz: 0.045 }, delay: 0.3 },
]

// MakerMap finds its script tag in the page to verify the badge, so that ships
// as is. What it draws lands in a hidden span; the hero has its own badge.
const makerMapScript = '<script src="https://www.makermap.lol/badge/themeadowapp.js" data-position="corner" async><' + '/script>'
// makermap.lol is blocked on some networks, so its badge shows only once loaded.
const makerMap = ref<HTMLImageElement | null>(null)
const makerMapOk = ref(false)
onMounted(() => { if (makerMap.value?.complete && makerMap.value.naturalWidth) makerMapOk.value = true })
</script>

<template>
  <main id="main" class="home">
    <section class="hero">
      <h1 class="shout"><span class="ink">Plant songs in</span> real places</h1>
      <p class="hero-line">Somewhere in your city, someone planted a song.</p>
      <div class="hero-badges">
        <AppStoreBadge :height="50" />
        <a href="https://www.producthunt.com/products/meadow-3?embed=true&utm_source=badge-featured&utm_medium=badge&utm_campaign=badge-meadow-3" target="_blank" rel="noopener noreferrer">
          <img src="https://api.producthunt.com/widgets/embed-image/v1/featured.svg?post_id=1258465&theme=light&t=1792213546560" alt="Meadow - Hidden songs on your walk, chosen by people, not algorithms | Product Hunt" width="231" height="50">
        </a>
        <a v-show="makerMapOk" href="https://www.makermap.lol/themeadowapp" target="_blank" rel="noopener noreferrer">
          <img ref="makerMap" src="https://www.makermap.lol/badge/themeadowapp.svg" alt="Connect with me on MakerMap" width="278" height="50" @load="makerMapOk = true" @error="makerMapOk = false">
        </a>
        <span class="makermap-script" aria-hidden="true" v-html="makerMapScript" />
      </div>
      <CoverFlow v-slot="{ song }" class="hero-flow">
        <PhoneStage class="hero-phone" :phones="hero" :song="song" float :fit-width="8.6" :fit-height="16.8" :threshold="0.2"
          label="An iPhone turning round to show a song playing in Meadow" />
      </CoverFlow>
      <a class="hero-down" href="#story" aria-label="Scroll down to see more" @click.prevent="toStory"><ArrowDown :size="24" :stroke-width="2.5" aria-hidden="true" /></a>
    </section>

    <section id="story" class="story">
      <p v-if="attribution?.ref" class="wrap invite">
        A friend sent you. When you sign up, enter their invite code <strong>{{ attribution.ref }}</strong>
        <button type="button" :aria-label="`Copy invite code ${attribution.ref}`" @click="copyCode">
          <Check v-if="copyStatus === 'Copied'" :size="15" aria-hidden="true" /><Copy v-else :size="15" aria-hidden="true" />
          {{ copyStatus === 'Copied' ? 'Copied' : 'Copy code' }}
        </button>
        <span class="sr" role="status" aria-live="polite">{{ copyStatus }}</span>
      </p>
      <div class="wrap">
        <h2 class="shout">Remember when music was <span class="green">something someone gave you?</span></h2>
        <p>A friend made you a mixtape. Your older sister handed you a CD and said, “Skip to track four.” For the next month, that song went everywhere with you.</p>
        <p>Somewhere along the way, we started letting play counts decide what to hear next. Meadow is our way back.</p>
        <SongRing class="story-records" />
        <p class="story-end">No charts. No algorithms. Just people sharing music with people.</p>
      </div>
    </section>

    <section class="spin">
      <div class="wrap">
        <h2 class="shout">Every song <span class="green">has a place</span></h2>
        <SongPath :songs="[mapSong, pick('XSCAPE')]" />
      </div>
    </section>

    <section class="trio">
      <h2 class="shout"><span class="mint">Music,</span> given by people</h2>
      <p class="trio-lead">Every song on the map is there because somebody nearby wanted you to hear it.</p>
      <PhoneStage class="trio-stage" :phones="trio" :song="trioSong" :fit-width="narrow ? 16 : 26" :fit-height="17.5"
        label="Three iPhones running Meadow: the feed, a song playing and the Garden filling up" />
      <div class="trio-end">
        <p class="works">Works with <strong>Apple Music</strong></p>
      </div>
    </section>

    <section class="quests">
      <div class="wrap quests-grid">
        <div>
          <h2 class="shout"><span class="mint">Walk, collect,</span> level up</h2>
          <p class="quests-lead">Daily and weekly quests earn XP. Level up to 50 and climb from Seed to Old Grove.</p>
          <QuestLadder />
        </div>
        <PhoneStage class="quests-phone" :phones="quests" :fit-width="9.6" :fit-height="17"
          label="Meadow's quests on an iPhone: claiming two rewards and reaching level 24" />
      </div>
    </section>

    <section class="skins">
      <div class="wrap">
        <h2 class="shout">Skins for <span class="green">your seeds</span></h2>
        <p class="skins-lead">Leave a vinyl record at the corner where you had your first date. Or a cherry blossom somewhere, just for fun.</p>
        <SkinRack />
      </div>
    </section>
  </main>
</template>

<style scoped>
.home { color: #fff; }

/* The App Store header's own gradient (Figma 1223:16643), run on to black. */
.hero { min-height: 100svh; overflow: clip; display: flex; flex-direction: column; padding-top: 76px; align-items: center; text-align: center;
  background: linear-gradient(#4ddb80 0%, #0f9e45 52%, #087533 74%, #054d21 90%, #03331a 100%); }
.hero .shout { width: min(1240px, 100% - 32px); margin-top: clamp(8px, 2.5vh, 32px); font-size: clamp(2.4rem, min(6.4vw, 9.8svh), 6.4rem); }
.hero-line { margin: clamp(12px, 2svh, 20px) 24px 0; font-size: clamp(17px, 1.5vw, 21px); font-weight: 500; text-wrap: balance; }
/* The phone stands tall behind the badges, the dates and "planted". */
.hero-badges { position: relative; z-index: 5; display: flex; flex-wrap: wrap; justify-content: center; align-items: center; gap: 10px 14px; margin: clamp(14px, 2.2svh, 24px) 16px 0; }
.hero-badges a { display: block; line-height: 0; }
.hero-badges img { display: block; }
.hero-flow { width: 100%; flex: 1; min-height: clamp(372px, 47svh, 760px); margin-top: 12px; }
/* Room under the dates for the reflections to finish in, and the way down. */
.hero-down { position: relative; z-index: 4; display: grid; place-items: center; width: 48px; height: 48px; margin: -2px 0 12px; border-radius: 50%; background: #fff; color: var(--deep); animation: nudge 2.4s ease-in-out infinite; }
.hero-down:hover { background: #4ddb80; }
.hero-down:focus-visible { outline: 3px solid #ffc94d; outline-offset: 3px; }
@keyframes nudge { 0%, 60%, 100% { transform: none; } 30% { transform: translateY(6px); } }
@media (prefers-reduced-motion: reduce) { .hero-down { animation: none; } }
.hero-phone { position: absolute !important; left: 50%; top: -64px; bottom: 6px; width: min(520px, 84vw); transform: translateX(-50%); }

.story { background: linear-gradient(#e9f8ee, #f6fcf8); color: #0b2a17; padding: clamp(72px, 9vw, 130px) 0 clamp(24px, 4vw, 56px); text-align: center; }
.makermap-script { display: none; }
.story .invite { margin: 0 auto clamp(48px, 6vw, 80px); font-size: 17px; line-height: 2; text-align: center; text-wrap: balance; }
.invite strong { font-family: ui-monospace, SFMono-Regular, Menlo, monospace; letter-spacing: 0.08em; }
.invite button { display: inline-flex; align-items: center; gap: 6px; min-height: 40px; margin-left: 8px; padding: 0 8px; border: 0; background: none; color: #087533; font-weight: 600; text-decoration: underline dotted; text-underline-offset: 5px; }
.sr { position: absolute; width: 1px; height: 1px; overflow: hidden; clip: rect(0 0 0 0); white-space: nowrap; }
.story .shout { max-width: 16em; margin-inline: auto; font-size: var(--t-section); color: var(--deep); }
.story p { max-width: 60ch; margin: 24px auto 0; font-size: 18px; line-height: 1.6; text-wrap: pretty; }
.story .shout + p { margin-top: 34px; }
.story-records { text-align: left; }
.story .story-end { margin-top: 18px; font-weight: 600; font-size: 20px; }

.spin { background: linear-gradient(#f6fcf8, #fff); color: #0b2a17; padding: clamp(72px, 10vw, 140px) 0; }
.spin .shout { text-align: center; font-size: var(--t-section); color: var(--deep); }

.trio { padding: clamp(80px, 10vw, 150px) 0 110px; text-align: center;
  background: radial-gradient(ellipse 60% 34% at 50% 66%, rgb(77 219 128 / 0.55), transparent 72%), linear-gradient(#0f9e45 0%, #087533 24%, #054d21 46%, #021a0b 72%, #000 92%); }
.trio .shout { width: min(1100px, 100% - 32px); margin-inline: auto; font-size: var(--t-section); }
.trio-lead { width: min(560px, 100% - 48px); margin: 22px auto 0; font-size: clamp(17px, 1.6vw, 21px); line-height: 1.45; color: rgb(255 255 255 / 0.92); }
.trio-stage { width: min(1240px, 100%); height: clamp(420px, 64vw, 800px); margin: 28px auto 0; }
.trio-end { display: grid; justify-items: center; gap: 24px; margin-top: 44px; }
.works { margin: 0; font-size: clamp(20px, 2vw, 26px); color: rgb(255 255 255 / 0.8); }
.works strong { display: block; font-size: clamp(28px, 2.8vw, 40px); line-height: 1.1; letter-spacing: -0.03em; color: #fff; }

.quests { background: linear-gradient(#000 0%, #03331a 34%, #087533 74%, #0f9e45 100%); padding: 40px 0 clamp(80px, 9vw, 130px); }
.quests-grid { display: grid; grid-template-columns: minmax(0, 1.25fr) minmax(0, 1fr); gap: clamp(24px, 5vw, 80px); align-items: center; }
.quests .shout { font-size: var(--t-section); }
.quests-lead { max-width: 34em; margin: 24px 0 0; font-size: clamp(17px, 1.5vw, 20px); line-height: 1.5; color: rgb(255 255 255 / 0.9); }
.quests-phone { height: min(760px, 88svh); }

.skins { background: linear-gradient(#f1fbf4, #fff); color: #0b2a17; padding: clamp(72px, 9vw, 130px) 0; text-align: center; }
.skins .shout { font-size: var(--t-section); color: var(--deep); }
.skins-lead { max-width: 38em; margin: 22px auto 0; text-wrap: balance; font-size: clamp(17px, 1.5vw, 20px); line-height: 1.5; }

@media (max-width: 860px) {
  .hero-flow { min-height: 372px; margin-top: 4px; }
  .hero-badges { gap: 8px; }
  .hero-badges img { width: auto; height: 40px; }
  .quests-grid { grid-template-columns: minmax(0, 1fr); }
  .quests-phone { height: 580px; }
  .trio-stage { height: 112vw; }
}
</style>
