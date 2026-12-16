<script setup lang="ts">
import { Check, Copy, UserRound } from '@lucide/vue'
import HeroSky from '~/components/home/HeroSky.vue'
import HomePhone from '~/components/home/HomePhone.vue'
import { HERO_SKY_PICK_SCRIPT } from '~/data/heroSkies'
import { logBetaEvent, readBetaAttribution, type BetaAttribution } from '~/utils/betaAttribution'

/**
 * The page every outbound post links to (plantasong.com/download?utm_…&ref=…).
 *
 * It began as the TestFlight invite page at /beta, which now redirects here (query kept), because posts,
 * ads and older invite links still use it. Since Meadow reached the App
 * Store (15 December 2026) it is the download page: /signup with two counts,
 * a visit and a tap on the App Store button, each with the link's tags, sent
 * to Meadow's own server (see ~/utils/betaAttribution for what is and is not
 * sent; the click is still named `testflight_click` there, because the server
 * only accepts the two original names). The button is a plain link, so
 * without JavaScript it still opens the App Store; only the counts are lost. The tags are read in the browser, not at render time,
 * because the page is prerendered and the query is not part of it.
 */
useMeadowSeo({
  title: 'Get Meadow — Meadow',
  description: 'Meadow is free on the App Store for iPhone. Plant a song where you stand, and walk to the songs people left near you.',
})
// Same sky as the home page, picked before first paint (see app/data/heroSkies.ts).
useHead({ script: [{ key: 'hero-sky', innerHTML: HERO_SKY_PICK_SCRIPT, tagPosition: 'head', tagPriority: 'critical' }] })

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
 * Ads whose creative names a song get a headline that keeps that promise.
 * Keyed by utm_content, which the ad links set; anything else (or no tags,
 * or the prerendered first paint) gets the default.
 */
const DEFAULT_HEADLINE = 'One tap and you’re in.'
const AD_HEADLINES: Record<string, string> = {
  'kpop-sky': 'Plant your favourite BTS song where you stand.',
  'kpop': 'Plant your favourite BTS song where you stand.',
  'g2-rap-sky': 'Plant your favourite Kendrick verse where you stand.',
}
const headline = computed(() => AD_HEADLINES[attribution.value?.content ?? ''] ?? DEFAULT_HEADLINE)

// The invite block only renders once the tags are read in the browser, so
// the button always has JavaScript behind it; the code itself stays plain,
// selectable text for anyone who copies it by hand.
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

function joined() {
  logBetaEvent(api, 'testflight_click', attribution.value ?? fromAddress())
}
</script>

<template>
  <main id="main" class="download-page">
    <!-- data-sky-hero: the header switches to white while this is under it. -->
    <section class="download-hero" data-sky-hero aria-labelledby="download-title">
      <div class="hero-scene" aria-hidden="true">
        <HeroSky />
        <div class="scene-wash" />
      </div>
      <div class="hero-copy">
        <h1 id="download-title" :class="{ long: headline !== DEFAULT_HEADLINE, pending: !attribution }">{{ headline }}</h1>
        <p class="hero-summary">Meadow is free on the App Store for iPhone.</p>
        <AppStoreBadge class="hero-cta" @click="joined" />
        <p class="hero-note">Free · iPhone with iOS 26.2 or later</p>
      </div>
      <!-- The real app rising out of the bottom edge, cropped, as on the home page. -->
      <div class="hero-phone">
        <HomePhone screen="map" sizes="(max-width: 767px) 62vw, 340px" eager
          alt="Meadow's map in Toronto: seed markers wearing album covers around your position." />
      </div>
    </section>

    <section class="download-steps" aria-labelledby="steps-title">
      <h2 id="steps-title">Getting Meadow takes about a minute.</h2>
      <p class="section-lede">It’s a free download from the App Store, and you make your account in the app.</p>
      <ol class="tiles">
        <li class="tile">
          <h3>Download Meadow.</h3>
          <p>It’s free on the App Store, for iPhone with iOS 26.2 or later.</p>
          <div class="tile-art">
            <img class="app-tile" src="/apple-touch-icon.png" alt="" width="96" height="96" />
            <AppStoreLink class="tile-pill tile-pill-blue" @click="joined">Get</AppStoreLink>
          </div>
        </li>
        <li class="tile">
          <h3>Make your account.</h3>
          <p>Continue with Apple or your email. Got an invite code? Enter it here.</p>
          <div class="tile-art">
            <span class="app-tile app-tile-blue" aria-hidden="true"><UserRound :size="44" /></span>
          </div>
        </li>
        <li class="tile tile-phone">
          <h3>Go for a walk.</h3>
          <p>Open Meadow outside. Songs appear as you get close.</p>
          <div class="tile-art tile-art-phone">
            <HomePhone screen="map" sizes="(max-width: 767px) 60vw, 240px" alt="" />
          </div>
        </li>
      </ol>
    </section>

    <section class="download-close" aria-labelledby="close-title">
      <h2 id="close-title">That’s it.</h2>
      <p v-if="attribution?.ref" class="download-invite">
        A friend sent you. When you sign up, enter their invite code <strong class="download-code">{{ attribution.ref }}</strong>
        <button type="button" class="download-copy" :aria-label="`Copy invite code ${attribution.ref}`" @click="copyCode">
          <Check v-if="copyStatus === 'Copied'" :size="14" aria-hidden="true" /><Copy v-else :size="14" aria-hidden="true" />
          {{ copyStatus === 'Copied' ? 'Copied' : 'Copy code' }}
        </button>
        <span class="visually-hidden" role="status" aria-live="polite">{{ copyStatus }}</span>
      </p>
      <AppStoreBadge class="close-cta" @click="joined" />
      <p class="promise">Collecting is free and unlimited. Meadow+ is optional.</p>
      <p class="privacy-note">This page counts visits and taps on the button, with the link's campaign tags. No cookies, no IP address, nothing about you, and nothing at all if your browser asks not to be tracked. <NuxtLink to="/privacy#website" class="text-link">Privacy</NuxtLink></p>
    </section>
  </main>
</template>

<style scoped>
.download-page { background: #fff; color: var(--foreground); }

/* ---- Hero: the home page's sky, one action, the app rising from below ---- */
.download-hero {
  position: relative;
  isolation: isolate;
  overflow: hidden;
  min-height: 100svh;
  display: flex;
  flex-direction: column;
  align-items: center;
  padding-top: 128px;
  color: #fff;
  background: #6aa9d4;
}
.hero-scene { position: absolute; inset: 0; z-index: -1; }
/* Same wash as the home hero, so white type keeps its contrast at the top. */
.scene-wash { position: absolute; inset: 0; background: linear-gradient(180deg, #0a2a5a59 0%, #0a2a5a26 30%, transparent 55%); }
.hero-copy { display: grid; justify-items: center; text-align: center; padding: 0 24px; }
h1 {
  margin: 0;
  max-width: 11ch;
  font-size: clamp(46px, 7.4vw, 96px);
  line-height: 0.98;
  font-weight: 700;
  letter-spacing: -0.03em;
  text-wrap: balance;
  text-shadow: 0 2px 30px #0f2f4a40;
}
/* An ad's own line is longer than the default, so it gets a wider measure
   and a smaller size to stay at two or three lines. */
h1.long { max-width: 17ch; font-size: clamp(40px, 5.6vw, 76px); }
/* The tags are only known in the browser, so the headline waits for them
   rather than showing the default and swapping. Without scripting it shows. */
h1.pending { visibility: hidden; }
@media (scripting: none) { h1.pending { visibility: visible; } }
.hero-summary { margin: 20px 0 0; font-size: clamp(16px, 1.5vw, 19px); line-height: 1.5; color: #ffffffeb; text-shadow: 0 1px 16px #0f2f4a55; }
.hero-cta { margin-top: 30px; box-shadow: 0 10px 30px #0f2f4a26; }
.hero-note { margin: 14px 0 0; font-size: 13px; color: #ffffffd9; text-shadow: 0 1px 12px #0f2f4a66; }
.hero-phone {
  flex: 1 0 220px;
  position: relative;
  width: 340px;
  margin-top: 40px;
  overflow: hidden;
}
/* Pinned to the hero's top edge of the slot, so the bottom edge crops it. */
.hero-phone :deep(.home-phone) { position: absolute; top: 0; left: 0; filter: drop-shadow(0 30px 40px #0b2a1c47); }

/* ---- Steps, Apple-style on white ---- */
.download-steps, .download-close { max-width: 1120px; margin: 0 auto; padding: 120px 24px 0; text-align: center; }
h2 { margin: 0 auto; max-width: 16ch; font-size: clamp(34px, 4.4vw, 56px); line-height: 1.05; font-weight: 700; letter-spacing: -0.025em; text-wrap: balance; }
.section-lede { margin: 20px auto 0; max-width: 60ch; font-size: 17px; line-height: 1.5; color: #5a6b5e; }
.tiles { list-style: none; margin: 72px 0 0; padding: 0; display: grid; grid-template-columns: repeat(3, 1fr); gap: 20px; text-align: left; }
.tile { display: flex; flex-direction: column; min-height: 420px; padding: 32px 32px 0; border-radius: 28px; background: #f5f5f7; overflow: hidden; }
.tile h3 { margin: 0; font-size: 22px; font-weight: 700; letter-spacing: -0.01em; }
.tile p { margin: 8px 0 0; font-size: 15px; line-height: 1.45; color: #5a6b5e; }
.tile-art { flex: 1; display: grid; place-content: center; justify-items: center; gap: 18px; padding: 24px 0 40px; }
.tile-art-phone { place-content: end center; padding: 24px 0 0; }
.tile-art-phone :deep(.home-phone) { width: 220px; margin-bottom: -120px; }
.app-tile { display: grid; place-items: center; width: 112px; height: 112px; border-radius: 26px; }
.app-tile-blue { background: #0a84ff; color: #fff; }
.tile-pill { display: inline-block; min-width: 76px; padding: 6px 18px; border-radius: 999px; font-size: 14px; font-weight: 600; text-align: center; }
.tile-pill-grey { background: #e3e3e8; color: #0a84ff; }
.tile-pill-blue { background: #0a84ff; color: #fff; }

/* ---- Close ---- */
.download-close { padding-bottom: 96px; }
.close-cta { margin-top: 36px; }
.promise { margin: 20px auto 0; max-width: 52ch; font-size: 15px; line-height: 1.5; }
.privacy-note { margin: 40px auto 0; max-width: 60ch; font-size: 12px; line-height: 1.5; color: #6c7a70; }

.download-invite { margin: 24px auto 0; max-width: 560px; font-size: 15px; }
.download-code { font-family: ui-monospace, SFMono-Regular, Menlo, monospace; letter-spacing: 0.08em; }
.download-copy {
  display: inline-flex; align-items: center; gap: 6px; margin-left: 10px; padding: 6px 12px;
  border: 1px solid color-mix(in srgb, var(--primary) 30%, transparent); border-radius: 999px;
  background: transparent; color: var(--primary); font: inherit; font-size: 0.875rem; cursor: pointer;
  vertical-align: middle;
}
.download-copy:hover { background: color-mix(in srgb, var(--accent) 12%, transparent); }
.download-copy:focus-visible { outline: 2px solid var(--primary); outline-offset: 2px; }
.visually-hidden { position: absolute; width: 1px; height: 1px; overflow: hidden; clip: rect(0 0 0 0); white-space: nowrap; }

@media (max-width: 767px) {
  .download-hero { padding-top: 108px; }
  h1 { font-size: 44px; }
  .hero-summary { max-width: 30ch; }
  .hero-phone { width: min(62vw, 260px); flex-basis: 180px; margin-top: 32px; }
  .download-steps, .download-close { padding-top: 88px; }
  .tiles { grid-template-columns: 1fr; margin-top: 48px; }
  .tile { min-height: 340px; }
}
</style>
