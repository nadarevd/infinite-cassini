<script setup lang="ts">
import InviteLine from '~/components/site/InviteLine.vue'
import PhoneStage, { type StagePhone } from '~/components/site/PhoneStage.vue'
import SongPath, { type WalkStop } from '~/components/site/SongPath.vue'
import { ALBUMS } from '~/site/albums'
import { logBetaEvent, readBetaAttribution, type BetaAttribution } from '~/utils/betaAttribution'

/**
 * The page every outbound post links to (plantasong.com/download?utm_…&ref=…).
 *
 * /beta redirects here with its query kept, because older posts and invite
 * links use it. The page sends two counts, a visit and a tap on the App Store
 * button, each with the link's tags, to Meadow's own server (see ~/utils/betaAttribution for what is and is not
 * sent; the click is still named `testflight_click` there, because the server
 * only accepts the two original names). The button is a plain link, so
 * without JavaScript it still opens the App Store; only the counts are lost.
 * The tags are read in the browser, not at render time, because the page is prerendered and the query is not part of it.
 */
useMeadowSeo({
  title: 'Get Meadow — Meadow',
  description: 'Meadow is free on the App Store for iPhone. Plant a song where you stand, and walk to the songs people left near you.',
})

const api = useRuntimeConfig().public.meadowApi
const attribution = ref<BetaAttribution | null>(null)

// The address bar, not useRoute(), and only once Nuxt is ready: on the
// prerendered page the router hydrates with the path it was rendered at (no
// query) and briefly writes that into the address bar, restoring the real
// one after mount. Reading in onMounted saw no tags at all.
function fromAddress(): BetaAttribution {
  return readBetaAttribution(Object.fromEntries(new URLSearchParams(window.location.search)))
}

onNuxtReady(() => {
  attribution.value = fromAddress()
  logBetaEvent(api, 'visit', attribution.value)
})

/*
 * Ads whose creative names a song get a headline, and a song on the phone,
 * that keep that promise. Keyed by utm_content, which the ad links set;
 * anything else (or no tags, or the prerendered first paint) gets the default.
 */
interface Pitch { dark: string; light: string; album: string }
const DEFAULT_PITCH: Pitch = { dark: 'One tap and', light: 'you’re in', album: 'folklore' }
const BTS: Pitch = { dark: 'Plant your favourite BTS song', light: 'where you stand', album: 'ARIRANG' }
const AD_PITCHES: Record<string, Pitch> = {
  'kpop-sky': BTS,
  'kpop': BTS,
  'g2-rap-sky': { dark: 'Plant your favourite Kendrick verse', light: 'where you stand', album: 'GNX' },
}
const pitch = computed(() => AD_PITCHES[attribution.value?.content ?? ''] ?? DEFAULT_PITCH)
const song = computed(() => ALBUMS.find(a => a.title === pitch.value.album) ?? ALBUMS[0]!)

const hero: StagePhone[] = [
  { screen: 'playing', from: {}, pose: { ry: -0.3, rx: 0.04, rz: 0.05 } },
]
/** The phone's first pose as a picture, one per pitch, for the wait until it is live. */
const still = computed(() => `/images/site/phone-${pitch.value.album.toLowerCase()}.webp`)
useHead({ link: [{ rel: 'preload', as: 'image', href: '/images/site/phone-folklore.webp', fetchpriority: 'high', tagPriority: 'critical' }] })
const STOPS: WalkStop[] = [
  { screen: 'store', skin: 'glossy', title: 'Download Meadow', text: 'It’s free on the App Store, for iPhone with iOS 26.2 or later.' },
  { screen: 'welcome', skin: 'sparkle', title: 'Make your account', text: 'Continue with Apple or your email. Got an invite code? There’s a spot for it.' },
  { screen: 'map', skin: 'cherry', title: 'Go for a walk', text: 'Open Meadow outside. Songs appear as you get close.' },
]

function joined() {
  logBetaEvent(api, 'testflight_click', attribution.value ?? fromAddress())
}
</script>

<template>
  <main id="main">
    <section class="hero">
      <div class="wrap hero-grid">
        <div class="hero-copy">
          <h1 class="shout" :class="{ pending: !attribution }">{{ pitch.dark }} <span>{{ pitch.light }}</span></h1>
          <p class="lead">Meadow is free on the App Store for iPhone. Walk to the songs people left near you, and leave one of your own.</p>
          <AppStoreBadge :height="58" @click="joined" />
          <p class="note">Free. iPhone with iOS 26.2 or later.</p>
          <InviteLine v-if="attribution?.ref" class="invite" :code="attribution.ref" />
        </div>
        <div class="hero-art">
          <div class="record" :style="{ '--tint': song.tint }" aria-hidden="true">
            <img :src="song.art.replaceAll('{s}', '400')" alt="" width="400" height="400">
          </div>
          <PhoneStage class="hero-phone" :phones="hero" :song="song" :still="still" float :fit-width="9.4" :fit-height="17.4" :threshold="0.15"
            label="An iPhone showing a song playing in Meadow" />
        </div>
      </div>
    </section>

    <section class="steps" aria-labelledby="steps-title">
      <div class="wrap">
        <h2 id="steps-title" class="shout">Outside in <span class="green">about a minute</span></h2>
        <SongPath :songs="[song, song]" :stops="STOPS" />
      </div>
    </section>

    <section class="close" aria-labelledby="close-title">
      <div class="wrap">
        <h2 id="close-title" class="shout">Something’s <span class="mint">playing out there</span></h2>
        <AppStoreBadge :height="58" @click="joined" />
        <p class="promise">Collecting is free and unlimited. Meadow+ is optional.</p>
        <p class="privacy-note">This page counts visits and taps on the button, with the link's campaign tags. No cookies, no IP address, nothing about you, and nothing at all if your browser asks not to be tracked. <NuxtLink to="/privacy#website">Privacy</NuxtLink></p>
      </div>
    </section>
  </main>
</template>

<style scoped>
/* Lighter for longer than --dawn: deep green text runs most of the way down. */
.hero { overflow: hidden; background: linear-gradient(#4ddb80, #2fbf63 78%, #14a54b); color: var(--deep); }
.hero-grid { display: grid; grid-template-columns: minmax(0, 1.05fr) minmax(0, 1fr); gap: clamp(16px, 3vw, 48px); align-items: center; min-height: min(100svh, 940px); }
.hero-copy { display: grid; justify-items: start; padding: 110px 0 64px; }
h1 { font-size: var(--t-page); }
h1 span { color: #fff; }
/* The tags are only known in the browser, so the headline waits for them
   rather than showing the default and swapping. Without scripting it shows. */
h1.pending { visibility: hidden; }
@media (scripting: none) { h1.pending { visibility: visible; } }
.lead { max-width: 27em; margin: 20px 0 30px; font-size: 18px; line-height: 1.5; font-weight: 500; text-wrap: pretty; }
.note { margin: 16px 0 0; font-size: 15px; font-weight: 500; }
.hero .invite { margin: 18px 0 0; padding: 0; text-align: left; }

.hero-art { position: relative; align-self: stretch; min-height: 700px; }
.hero-phone { position: absolute; inset: 84px 0 0; }
/* The song on the phone, as a record turning behind it. */
.record { position: absolute; top: 54%; left: 62%; width: min(560px, 46vw); aspect-ratio: 1; margin: calc(min(560px, 46vw) / -2) 0 0 calc(min(560px, 46vw) / -2); border-radius: 50%; display: grid; place-items: center;
  background: repeating-radial-gradient(circle, #0c0c0d 0 2px, #202023 2px 4px); box-shadow: 0 30px 70px rgb(0 40 16 / 0.35); animation: turn 14s linear infinite; }
/* Light on the grooves stays put on a real record, but turning reads better. */
.record::before { content: ''; position: absolute; inset: 0; border-radius: 50%; background: conic-gradient(from 20deg, transparent 0 8%, rgb(255 255 255 / 0.2) 13%, transparent 19% 58%, rgb(255 255 255 / 0.16) 63%, transparent 69%); }
.record img { position: relative; width: 38%; height: auto; border-radius: 50%; background: var(--tint); box-shadow: 0 0 0 5px #0c0c0d; }
@keyframes turn { to { transform: rotate(360deg); } }

.steps { background: linear-gradient(#e9f8ee, #f9fdfa 30%); padding: clamp(72px, 9vw, 120px) 0 0; }
.steps h2 { margin-bottom: clamp(8px, 2vw, 24px); font-size: var(--t-section); text-align: center; color: var(--deep); }

.close { position: relative; background: linear-gradient(#0f9e45, #087533 40%, #03331a 78%, #000); color: #fff; padding: clamp(80px, 9vw, 130px) 0 clamp(72px, 8vw, 110px); text-align: center; }
.close h2 { margin-bottom: 30px; font-size: var(--t-section); }
.promise { margin: 20px 0 0; font-size: 17px; }
.privacy-note { max-width: 60ch; margin: 56px auto 0; font-size: 14px; line-height: 1.55; color: rgb(255 255 255 / 0.78); text-wrap: pretty; }
.privacy-note a { color: #fff; text-decoration: underline; text-underline-offset: 3px; }

@media (max-width: 860px) {
  .hero-grid { grid-template-columns: minmax(0, 1fr); gap: 0; min-height: 0; }
  .hero-copy { justify-items: center; padding: 104px 0 0; text-align: center; }
  .lead { margin: 16px 0 24px; font-size: 17px; }
  .hero .invite { text-align: center; }
  /* The phone rises out of the bottom edge. */
  .hero-art { min-height: 0; height: 440px; margin: 8px -24px 0; overflow: hidden; }
  .hero-phone { inset: 0; height: 620px; }
  .record { top: 290px; left: 50%; width: 400px; margin: -200px 0 0 -200px; }
}
@media (prefers-reduced-motion: reduce) { .record { animation: none; } }
</style>
