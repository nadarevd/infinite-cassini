<script setup lang="ts">
import { Pause, Play } from '@lucide/vue'
import HomePhone from '~/components/home/HomePhone.vue'
import HomeSeedPin from '~/components/home/HomeSeedPin.vue'
import HomeLiveActivity from '~/components/home/HomeLiveActivity.vue'

const video = ref<HTMLVideoElement | null>(null)
const paused = ref(true)
const source = ref<string>()
const videoURL = 'https://d8j0ntlcm91z4.cloudfront.net/user_38xzZboKViGWJOttwIXH07lWA1P/hf_20260602_150901_c45b90ec-18d7-42ff-90e2-b95d7109e330.mp4'
let motionQuery: MediaQueryList | undefined
async function playVideo() {
  source.value = videoURL
  await nextTick()
  try { await video.value?.play() } catch { paused.value = true }
}
function updateMotion() {
  if (motionQuery?.matches) video.value?.pause()
  else void playVideo()
}
function togglePlayback() { if (paused.value) void playVideo(); else video.value?.pause() }
/*
 * The video waits for the page's load event. Started on mount, its first
 * megabytes shared a slow phone connection with the hero still, which is the
 * Largest Contentful Paint; the still is what people see until then anyway.
 */
function startMotion() { updateMotion(); motionQuery?.addEventListener('change', updateMotion) }
onMounted(() => {
  motionQuery = window.matchMedia('(prefers-reduced-motion: reduce)')
  if (document.readyState === 'complete') startMotion()
  else window.addEventListener('load', startMotion, { once: true })
})
onBeforeUnmount(() => { window.removeEventListener('load', startMotion); motionQuery?.removeEventListener('change', updateMotion) })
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
      <!--
        The still is its own <img>, not the video's `poster`, so it can carry a
        srcset: a phone takes the 41KB portrait crop, a desktop 203KB. The
        media query must match the preload in pages/index.vue exactly, or the
        browser fetches two images. The video sits on top and is transparent
        until its first frame.
      -->
      <picture>
        <source media="(max-width: 600px)" type="image/webp" srcset="/images/meadow-hero-mobile.webp" />
        <source media="(min-width: 601px)" type="image/webp"
          srcset="/images/meadow-hero-800.webp 800w, /images/meadow-hero-1280.webp 1280w, /images/meadow-hero-1920.webp 1920w"
          sizes="100vw" />
        <img class="hero-backdrop hero-still" src="/images/meadow-hero-1280.jpg"
          srcset="/images/meadow-hero-800.jpg 800w, /images/meadow-hero-1280.jpg 1280w, /images/meadow-hero-1920.jpg 1920w"
          sizes="100vw" width="1920" height="1085" alt="" fetchpriority="high" decoding="async" />
      </picture>
      <video ref="video" class="hero-backdrop hero-motion" :src="source" muted autoplay loop playsinline preload="metadata"
        disablepictureinpicture @play="paused = false" @pause="paused = true" @error="paused = true" />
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
      <div class="pins" aria-hidden="true">
        <HomeSeedPin class="pin pin-a" :size="46" />
        <HomeSeedPin class="pin pin-b" art="/images/sos.webp" skin="gold" :size="62" />
        <HomeSeedPin class="pin pin-c" art="/images/pinkwhite.webp" skin="cherry" :size="54" />
        <HomeSeedPin class="pin pin-d" :size="40" skin="glossy" />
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
    <button class="motion-toggle" :title="paused ? 'Play background video' : 'Pause background video'"
      :aria-label="paused ? 'Play background video' : 'Pause background video'" @click="togglePlayback">
      <Play v-if="paused" :size="16" /><Pause v-else :size="16" />
    </button>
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
.hero-backdrop { position: absolute; inset: 0; width: 100%; height: 100%; object-fit: cover; object-position: center 40%; }
.hero-still { z-index: -1; }
.scene-wash {
  position: absolute; inset: 0;
  background: linear-gradient(180deg, #0f3552a6 0%, #17405a70 28%, #18384b26 50%, transparent 66%);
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
.hero-stage { position: relative; z-index: 1; width: min(1180px, 100%); height: 640px; margin: 56px auto 0; }
.phones { position: absolute; inset: 0; }
.phone { position: absolute; top: 0; left: 50%; filter: drop-shadow(0 30px 40px #0b2a1c47); }
.phone-center { width: 300px; margin-left: -150px; z-index: 3; }
.phone-left { width: 260px; margin-left: -400px; top: 74px; transform: rotate(-7deg); z-index: 2; }
.phone-right { width: 260px; margin-left: 140px; top: 74px; transform: rotate(7deg); z-index: 2; }

.pins { position: absolute; inset: 0; }
.pin { position: absolute; }
.pin-a { left: 7%; top: 70px; opacity: 0.92; }
.pin-b { left: 3%; top: 250px; }
.pin-c { right: 4%; top: 210px; }
.pin-d { right: 8%; top: 60px; opacity: 0.9; }

.hero-toast { position: absolute; z-index: 4; width: max-content; left: calc(50% - 610px); top: 380px; transform: rotate(-3deg); }
.toast-body { display: flex; align-items: center; gap: 12px; padding: 12px 18px 12px 14px; color: #0e130f; text-align: left; }
.toast-body strong { display: block; font-size: 15px; font-weight: 600; }
.toast-body span { display: block; font-size: 13px; color: #3c4740; margin-top: 1px; }
.hero-activity { position: absolute; z-index: 4; left: calc(50% + 290px); top: 340px; transform: rotate(3deg); }

.hero-fade {
  position: absolute; left: 0; right: 0; bottom: 0; height: 240px; z-index: 5; pointer-events: none;
  background: linear-gradient(180deg, transparent 0%, color-mix(in srgb, var(--background) 70%, transparent) 55%, var(--background) 100%);
}
.motion-toggle {
  position: absolute; right: 28px; bottom: 260px; z-index: 6;
  width: 36px; height: 36px; display: grid; place-items: center;
  color: #fff; border: 1px solid #ffffff70; border-radius: 50%; background: #ffffff1f; backdrop-filter: blur(12px);
}

@media (max-width: 1080px) {
  .hero-toast { left: 2%; top: 420px; }
  .hero-activity { left: auto; right: 1%; top: 380px; }
  .pin-a, .pin-d { display: none; }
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
  .phone-right { width: 46vw; max-width: 200px; margin-left: 12vw; top: 56px; transform: rotate(6deg); }
  .pins, .hero-toast { display: none; }
  .hero-activity { left: 50%; right: auto; top: 330px; transform: translateX(-50%) rotate(-2deg) scale(0.86); transform-origin: top center; }
  .hero-fade { height: 180px; }
  .motion-toggle { right: 16px; bottom: auto; top: 76px; }
}
@media (max-width: 380px) {
  h1 { font-size: 42px; }
  .hero-stage { height: 470px; }
}
</style>
