<script setup lang="ts">
import { Pause, Play } from '@lucide/vue'
import HomePhone from '~/components/home/HomePhone.vue'
import HomeSeedPin from '~/components/home/HomeSeedPin.vue'

/**
 * Five markers in the lower band beside the phones, as vector exports from
 * Figma Meadow/Markers: Cherry Blossom, Eldertree, Glossy, Vinyl and Liked.
 */
const pins = [
  { skin: 'cherry', w: 125 }, { skin: 'eldertree', w: 115 }, { skin: 'state-liked', w: 82 },
  { skin: 'glossy', w: 112 }, { skin: 'vinyl', w: 118 },
]
import HomeLiveActivity from '~/components/home/HomeLiveActivity.vue'

import HeroSky from '~/components/home/HeroSky.vue'
import { HERO_SKIES, HERO_SKY_DEFAULT, type HeroSky as Sky } from '~/data/heroSkies'
import type { DotTexture } from '~/composables/useDotTexture'

/** The pause button stops the sky's drifting clouds. */
const paused = ref(false)

/*
 * Development only: switch between the four skies to compare them in place.
 * Production always shows HERO_SKY_DEFAULT; the switcher is not rendered.
 */
const isDev = import.meta.dev
const dots = useDotTexture()
const DOT_MODES: { id: DotTexture; name: string }[] = [{ id: 'off', name: 'Off' }, { id: 'gutters', name: 'Margins' }, { id: 'full', name: 'Full' }]
function pickDots(id: DotTexture) {
  dots.value = id
  try { localStorage.setItem('meadow.dev.dots', id) } catch {}
}
const sky = ref<Sky['id']>(HERO_SKY_DEFAULT)
function pickSky(id: Sky['id']) {
  sky.value = id
  try { localStorage.setItem('meadow.dev.heroSky', id) } catch {}
}
onMounted(() => {
  if (!isDev) return
  try {
    const saved = localStorage.getItem('meadow.dev.heroSky') as Sky['id'] | null
    if (saved && HERO_SKIES.some(s => s.id === saved)) sky.value = saved
    const savedDots = localStorage.getItem('meadow.dev.dots') as DotTexture | null
    if (savedDots && DOT_MODES.some(d => d.id === savedDots)) dots.value = savedDots
  } catch {}
})
</script>

<template>
  <!--
    The hero says what the app's own welcome screen says, in its words and
    with its two buttons, then shows the app: three real screens in the
    iPhone frame from the design file, standing in the meadow. The seeds in
    the grass are map markers as the app draws them, two revealed and two
    still a mystery, which is how a walk looks from 500 m out.
  -->
  <section class="discovery-hero" aria-labelledby="hero-title">
    <div class="hero-scene" aria-hidden="true">
      <HeroSky :sky="sky" :paused="paused" />
      <div class="scene-wash" />
    </div>

    <div class="hero-copy">
      <h1 id="hero-title">Every song<br />has a place.</h1>
      <p class="hero-summary">Real people plant songs across the city.<br class="wide-break" /> You have to walk to them. That's it.</p>
      <div class="hero-actions">
        <AppStoreLink class="button-app button-app-light"><Play :size="17" fill="currentColor" aria-hidden="true" />Join the beta</AppStoreLink>
        <NuxtLink to="/demo" class="button-app button-app-dark">Try it in your browser</NuxtLink>
      </div>
      <p class="hero-note">Free public beta on TestFlight · iPhone with iOS 26.2 or later</p>
    </div>

    <div class="hero-stage">
      <!--
        Markers from the Figma marker system (Meadow/Markers, "00 · Hero board"
        and the 030 skins), exported at 3x. They sprout in the way the app's
        markers enter the map (Figma 12 · Marker lifecycle), then idle.
      -->
      <div class="pins" aria-hidden="true">
        <span v-for="(pin, index) in pins" :key="pin.skin" class="pin" :class="`pin-${pin.skin}`"
          :style="{ '--d': `${index * 90 + 250}ms`, '--w': `${pin.w}px` }">
          <img :src="`/images/app/markers/marker-${pin.skin}.svg`" alt="" width="197" height="251" />
        </span>
      </div>
      <div class="phones">
        <HomePhone class="phone phone-left" screen="seed" sizes="(max-width: 767px) 0px, 260px"
          alt="A seed opened in Meadow: Harvest Moon by Neil Young, 22 pickups, 126 m away, with a note pinned by Meadow and two comments." />
        <HomePhone class="phone phone-right" screen="garden" sizes="(max-width: 767px) 46vw, 260px"
          alt="The Garden in Meadow: a grid of album covers for every song collected on walks." />
        <HomePhone class="phone phone-center" screen="map" sizes="(max-width: 767px) 62vw, 300px" eager
          alt="Meadow's map in Toronto: seed markers wearing album covers around your position, with the 50 metre ring drawn around you." />
      </div>

      <BaseLiquidGlass class="hero-toast" :radius="22" :displacement="24" :blur="0.6" :saturation="160" :aberration="0" over-light
        tint="rgb(255 255 255 / 0.72)">
        <div class="toast-body">
          <HomeSeedPin :size="26" aria-hidden="true" />
          <div>
            <strong>Something's planted here</strong>
            <span>320 m away. Get within 50 m to hear it.</span>
          </div>
        </div>
      </BaseLiquidGlass>

      <HomeLiveActivity class="hero-activity" :scale="0.86" />
    </div>

    <div class="hero-fade" aria-hidden="true" />
    <button class="motion-toggle" :title="paused ? 'Play the sky' : 'Pause the sky'"
      :aria-label="paused ? 'Play the sky' : 'Pause the sky'" @click="paused = !paused">
      <Play v-if="paused" :size="16" /><Pause v-else :size="16" />
    </button>
    <!-- Teleported: inside the hero it shares the hero's stacking context, so later sections covered it. -->
    <Teleport v-if="isDev" to="body">
    <div class="dev-sky" role="group" aria-label="Hero sky and dot texture (development only)">
      <span>Sky</span>
      <button v-for="s in HERO_SKIES" :key="s.id" :aria-pressed="sky === s.id" @click="pickSky(s.id)">{{ s.name }}</button>
      <span>Dots</span>
      <button v-for="d in DOT_MODES" :key="d.id" :aria-pressed="dots === d.id" @click="pickDots(d.id)">{{ d.name }}</button>
    </div>
    </Teleport>
  </section>
</template>

<style scoped>
.discovery-hero {
  position: relative;
  isolation: isolate;
  overflow: hidden;
  color: #fff;
  background: #6aa9d4;
  padding-top: 132px;
}

/* The meadow fills the hero; the phones stand in its lower half. */
.hero-scene { position: absolute; inset: 0; z-index: -2; }
.scene-wash {
  position: absolute; inset: 0;
  background: linear-gradient(180deg, #0a2a5a59 0%, #0a2a5a26 30%, transparent 55%);
}

.hero-copy { position: relative; z-index: 3; display: grid; justify-items: center; text-align: center; padding: 0 24px; }
h1 {
  margin: 0;
  font-size: clamp(46px, 7.4vw, 96px);
  line-height: 0.98;
  font-weight: 700;
  letter-spacing: -0.03em;
  text-wrap: balance;
  text-shadow: 0 2px 30px #0f2f4a40;
}
.hero-summary {
  margin: 22px 0 0;
  font-size: clamp(16px, 1.5vw, 19px);
  line-height: 1.5;
  color: #ffffffeb;
  text-shadow: 0 1px 16px #0f2f4a55;
}
.hero-actions { display: flex; flex-wrap: wrap; justify-content: center; gap: 12px; margin-top: 32px; }
.hero-actions .button-app { min-width: 210px; box-shadow: 0 10px 30px #0f2f4a26; }
.hero-note { margin: 16px 0 0; text-wrap: balance; font-size: 13px; color: #ffffffd9; text-shadow: 0 1px 12px #0f2f4a66; }

/* ---- Stage: phones, pins, the toast and the Lock Screen card ---- */
.hero-stage { position: relative; z-index: 1; width: min(1180px, 100%); height: 700px; margin: 56px auto 0; }
.phones { position: absolute; inset: 0; top: 40px; }
.phone { position: absolute; top: 0; left: 50%; filter: drop-shadow(0 30px 40px #0b2a1c47); }
/* Measured from the SpeakSilq reference: the centre phone upright and in
   front; the left one lower, turned -14deg and tucked behind; the right one
   higher, turned +14deg and tucked behind. Only the outer edges show. */
.phone-center { width: 330px; margin-left: -165px; z-index: 3; }
.phone-left { width: 300px; margin-left: -292px; top: 184px; transform: rotate(-14deg); z-index: 2; }
.phone-right { width: 300px; margin-left: 2px; top: 72px; transform: rotate(14deg); z-index: 2; }

.pins { position: absolute; inset: 0; z-index: 4; pointer-events: none; }
.pin { position: absolute; width: var(--w); animation: sprout 620ms cubic-bezier(0.34, 1.56, 0.64, 1) var(--d) both; transform-origin: 50% 100%; }
.pin img { display: block; width: 100%; height: auto; filter: drop-shadow(0 14px 18px #0b2a1c40); animation: idle 5.5s ease-in-out calc(var(--d) + 700ms) infinite alternate; }
.pin-cherry { left: 0; top: 330px; }
.pin-eldertree { left: 10%; top: 455px; }
.pin-state-liked { left: 2%; top: 545px; }
.pin-glossy { right: 1%; top: 420px; }
.pin-vinyl { right: 11%; top: 520px; }
@keyframes sprout { from { transform: translateY(24px) scale(0); opacity: 0; } to { transform: none; opacity: 1; } }
@keyframes idle { from { transform: translateY(0) rotate(-1.5deg); } to { transform: translateY(-8px) rotate(1.5deg); } }
@media (prefers-reduced-motion: reduce) { .pin, .pin img { animation: none; } }

.hero-toast { position: absolute; z-index: 4; width: max-content; left: calc(50% - 560px); top: 230px; transform: rotate(-3deg); }
.toast-body { display: flex; align-items: center; gap: 12px; padding: 12px 18px 12px 14px; color: #0e130f; text-align: left; }
.toast-body strong { display: block; font-size: 15px; font-weight: 600; }
.toast-body span { display: block; font-size: 13px; color: #3c4740; margin-top: 1px; }
.hero-activity { position: absolute; z-index: 4; left: calc(50% + 250px); top: 250px; transform: rotate(-4deg); }

.hero-fade {
  position: absolute; left: 0; right: 0; bottom: 0; height: 110px; z-index: 5; pointer-events: none;
  background: linear-gradient(180deg, transparent 0%, color-mix(in srgb, var(--background) 75%, transparent) 60%, var(--background) 100%);
}
.dev-sky {
  position: fixed; left: 16px; bottom: 16px; z-index: 2147483000; display: flex; align-items: center; gap: 4px;
  padding: 5px; border-radius: 999px; background: #0e130fe6; color: #fff; font-size: 12px; box-shadow: 0 8px 24px #0003;
}
.dev-sky span { padding: 0 8px; opacity: .6; }
.dev-sky span:not(:first-child) { margin-left: 6px; border-left: 1px solid #ffffff33; padding-left: 12px; }
.dev-sky button { border: 0; border-radius: 999px; padding: 6px 11px; background: transparent; color: #fff; font-size: 12px; }
.dev-sky button[aria-pressed="true"] { background: #fff; color: #000; }
.motion-toggle {
  position: absolute; right: 28px; bottom: 130px; z-index: 6;
  width: 36px; height: 36px; display: grid; place-items: center;
  color: #fff; border: 1px solid #ffffff70; border-radius: 50%; background: #ffffff1f; backdrop-filter: blur(12px);
}

@media (max-width: 1080px) {
  .hero-toast { left: 2%; top: 420px; }
  .hero-activity { left: auto; right: 1%; top: 380px; }
  .pin-state-liked { display: none; }
}

@media (max-width: 767px) {
  .discovery-hero { padding-top: 112px; }
  .wide-break { display: none; }
  .hero-summary { max-width: 30ch; }
  .hero-actions { display: grid; grid-template-columns: 1fr; width: 100%; max-width: 360px; }
  .hero-actions .button-app { width: 100%; }
  .hero-stage { height: 520px; margin-top: 40px; }
  .phone-left { display: none; }
  .phone-center { width: 62vw; max-width: 270px; margin-left: calc(-31vw - 8vw); }
  .phone-right { width: 46vw; max-width: 200px; margin-left: 12vw; top: 56px; transform: rotate(12deg); }
  .hero-toast { display: none; }
  .pin { width: calc(var(--w) * 0.55); }
  .pin-eldertree, .pin-glossy { display: none; }
  .pin-cherry { left: -2%; top: 150px; } .pin-vinyl { right: -2%; top: 20px; }
  .hero-activity { left: 50%; right: auto; top: 330px; transform: translateX(-50%) rotate(-2deg) scale(0.86); transform-origin: top center; }
  .hero-fade { height: 90px; }
  .motion-toggle { right: 16px; bottom: auto; top: 76px; }
}
@media (max-width: 380px) {
  h1 { font-size: 42px; }
  .hero-stage { height: 470px; }
}
</style>
