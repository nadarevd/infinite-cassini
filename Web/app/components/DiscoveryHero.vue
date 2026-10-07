<script setup lang="ts">
import { ArrowDown, ArrowRight, Pause, Play } from '@lucide/vue'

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
  <section class="discovery-hero" aria-labelledby="hero-title">
    <!--
      The still is its own <img>, not the video's `poster`.

      A poster attribute takes one fixed file, so every visitor was downloading
      the 3828px, 1.9MB original — it was the Largest Contentful Paint on the
      home page and most of a 3s LCP. As an image it can carry a srcset, so a
      phone takes 41KB (the portrait source below) and a desktop 203KB, and WebP with a JPEG fallback does
      the rest. The video sits on top and is transparent until its first frame,
      so the still shows through until the motion actually starts.
    -->
    <picture>
      <!--
        Phones get a portrait crop. The hero is ~390x780 CSS px, so with
        object-fit: cover the landscape files are cropped to their middle
        third anyway, and at 3x DPR `sizes="100vw"` picked the 116KB
        1280px file. This is that middle third, 640px wide, 41KB. The media
        query must match the preload in pages/index.vue exactly, or the
        browser fetches two images.
      -->
      <source
        media="(max-width: 600px)"
        type="image/webp"
        srcset="/images/meadow-hero-mobile.webp"
      />
      <source
        media="(min-width: 601px)"
        type="image/webp"
        srcset="/images/meadow-hero-800.webp 800w, /images/meadow-hero-1280.webp 1280w, /images/meadow-hero-1920.webp 1920w"
        sizes="100vw"
      />
      <img
        class="hero-backdrop hero-still"
        src="/images/meadow-hero-1280.jpg"
        srcset="/images/meadow-hero-800.jpg 800w, /images/meadow-hero-1280.jpg 1280w, /images/meadow-hero-1920.jpg 1920w"
        sizes="100vw"
        width="1920"
        height="1085"
        alt=""
        aria-hidden="true"
        fetchpriority="high"
        decoding="async"
      />
    </picture>
    <video ref="video" class="hero-backdrop hero-motion" :src="source" muted autoplay loop playsinline preload="metadata" disablepictureinpicture aria-hidden="true" @play="paused = false" @pause="paused = true" @error="paused = true" />
    <div class="scene-wash" />
    <div class="hero-copy">
      <h1 id="hero-title"><img src="/meadow-logo.svg" alt="Meadow" width="169" height="39" fetchpriority="high" /></h1>
      <p class="hero-promise">Songs left in places.<br />Found on foot.</p>
      <p class="hero-summary">Walk within 80 metres of a seed to hear it, and within 50 to keep it.<br class="desktop-break" /> Plant your own where you stand.</p>
      <AppStoreLink class="button hero-cta">Join the beta <ArrowRight :size="18" /></AppStoreLink>
      <p class="ios-note">Public beta on TestFlight · iPhone · Collecting is free</p>
    </div>
    <div class="hero-bottom"><a href="#inside-meadow" aria-label="Explore Meadow" title="Explore Meadow"><ArrowDown :size="22" /></a><button class="motion-toggle" :title="paused ? 'Play background video' : 'Pause background video'" :aria-label="paused ? 'Play background video' : 'Pause background video'" @click="togglePlayback"><Play v-if="paused" :size="16" /><Pause v-else :size="16" /></button></div>
  </section>
</template>

<style scoped>
.discovery-hero { position: relative; isolation: isolate; display: grid; place-items: center; height: 92svh; min-height: 650px; max-height: 1080px; overflow: hidden; background: #368bba; color: white; }
.hero-backdrop { position: absolute; inset: 0; width: 100%; height: 100%; object-fit: cover; object-position: center; z-index: -3; }
/* The still sits under the video, which is transparent until it paints. */
.hero-still { z-index: -4; }
.scene-wash { position: absolute; inset: 0; z-index: -2; background: linear-gradient(180deg, #163d5920, #18384b55 35%, #18384b45 65%, #12352466); }
.hero-copy { padding: 108px 24px 118px; text-align: center; text-shadow: 0 2px 20px #16344760; }
h1 { margin: 0 auto 34px; width: min(460px, 78%); }
h1 img { display: block; width: 100%; height: auto; filter: drop-shadow(0 3px 16px #17384b30); }
.hero-promise { font-size: 48px; line-height: 1.12; font-weight: 500; margin: 0 0 24px; text-wrap: balance; }
.hero-summary { font-size: 16px; line-height: 1.8; margin: 0; color: #fff; }
.hero-cta { margin-top: 28px; padding: 15px 30px; min-height: 50px; background: #f4ffd8; color: #244f32; border: 1px solid #ffffffa0; font-size: 14px; font-weight: 700; text-shadow: none; box-shadow: 0 6px 24px #183d2820; }
.hero-cta:hover { background: white; }
.ios-note { font-size: 11px; margin: 15px 0 0; }
.hero-bottom { position: absolute; bottom: 22px; left: 32px; right: 32px; display: flex; justify-content: space-between; align-items: center; }
.hero-bottom > a { position: absolute; left: 50%; transform: translateX(-50%); display: grid; place-items: center; width: 44px; height: 44px; border: 1px solid #ffffff70; border-radius: 50%; background: #ffffff15; backdrop-filter: blur(12px); }
.hero-bottom .motion-toggle { margin-left: auto; }
.motion-toggle { width: 36px; height: 36px; display: grid; place-items: center; color: white; border: 1px solid #ffffff70; border-radius: 50%; background: #ffffff15; backdrop-filter: blur(12px); }
@media (max-width: 767px) { .discovery-hero { min-height: 620px; height: 92svh; }.hero-copy { padding: 110px 24px 100px; }h1 { width: min(340px, 90%); margin-bottom: 32px; }.hero-promise { font-size: 34px; }.hero-summary { font-size: 14px; max-width: 340px; }.desktop-break { display: none; }.hero-bottom { left: 20px; right: 20px; }.hero-bottom > a { font-size: 10px; }.ios-note { font-size: 10px; } }
@media (max-width: 359px) { .hero-promise { font-size: 29px; }.hero-summary { font-size: 13px; }.hero-copy { padding-inline: 20px; } }
</style>