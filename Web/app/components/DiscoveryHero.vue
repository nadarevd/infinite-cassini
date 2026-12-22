<script setup lang="ts">
import { Pause, Play } from '@lucide/vue'
import HomePhone from '~/components/home/HomePhone.vue'
import HomeSeedPin from '~/components/home/HomeSeedPin.vue'

/**
 * Six markers in the lower band, three a side, laid out as mirror images:
 * each pair shares a size, a height and a distance from its edge, and leans
 * the same amount away from the phones (left side counter-clockwise, right
 * side clockwise). They are transparent 3x WebP exports of the marker
 * instances on the Figma page Meadow/Markers.
 *
 * A marker is placed by its tip, not its image box, because every export has
 * different padding around it: `x` is the tip's distance from its own edge of
 * the stage, `y` its distance from the top, `disc` the drawn width of the
 * round head (0.70 of the image width in every export), `r` the lean in
 * degrees. `tx`/`ty` are where the tip sits inside the image, measured from
 * the files' opaque pixels.
 */
const PAIRS = [
  { x: 96, y: 522, disc: 104, r: 10, left: 'cherry', right: 'glossy' },
  { x: 236, y: 606, disc: 78, r: 34, left: 'eldertree', right: 'vinyl' },
  { x: 92, y: 664, disc: 54, r: 58, left: 'liked', right: 'sparkle' },
] as const
const ART = {
  cherry: { iw: 476, ih: 570, tx: 0.4985, ty: 0.8825 },
  eldertree: { iw: 491, ih: 606, tx: 0.5127, ty: 0.8878 },
  vinyl: { iw: 476, ih: 570, tx: 0.4985, ty: 0.8825 },
  glossy: { iw: 562, ih: 710, tx: 0.4986, ty: 0.8352 },
  liked: { iw: 419, ih: 603, tx: 0.4985, ty: 0.8541 },
  sparkle: { iw: 476, ih: 570, tx: 0.4985, ty: 0.8825 },
} as const
const pins = PAIRS.flatMap((pair, rank) =>
  (['left', 'right'] as const).map((side) => {
    const skin = pair[side]
    return { skin, side, rank, ...pair, r: side === 'left' ? -pair.r : pair.r, w: Math.round(pair.disc / 0.7), ...ART[skin] }
  }),
)
import HomeLiveActivity from '~/components/home/HomeLiveActivity.vue'

import HeroSky from '~/components/home/HeroSky.vue'

// The badge image is served by makermap.lol, which some networks block. The
// link stays hidden until the image has really loaded, so a blocked badge
// never shows as a broken image with its alt text over the sky.
const makerMapOk = ref(false)
const makerMapImg = ref<HTMLImageElement | null>(null)
onMounted(() => {
  // The image may have finished loading before hydration attached @load.
  const img = makerMapImg.value
  if (img?.complete && img.naturalWidth > 0) makerMapOk.value = true
})
const makerMapScript =
  '<script src="https://www.makermap.lol/badge/themeadowapp.js" data-position="corner" async><' + '/script>'

/** The pause button stops the sky's drifting clouds. */
const paused = ref(false)
// Preserve SaaSCity’s exact verification markup in the server response.
const saasCityBadge = `<a href="https://saascity.io" target="_blank" rel="noopener">
  <img src="https://saascity.io/badges/featured-dark.svg" alt="Featured on SaaSCity" width="150" height="54" />
</a>`
</script>

<template>
  <!--
    The hero says what the app's own welcome screen says, in its words and
    with its two buttons, then shows the app: three real screens in the
    iPhone frame from the design file, standing in the meadow. The seeds in
    the grass are map markers as the app draws them, two revealed and two
    still a mystery, which is how a walk looks from 500 m out.
  -->
  <section class="discovery-hero" data-sky-hero aria-labelledby="hero-title">
    <div class="hero-scene" aria-hidden="true">
      <HeroSky :paused="paused" />
      <div class="scene-wash" />
    </div>

    <div class="hero-copy">
      <h1 id="hero-title">Someone left<br />a song for you.</h1>
      <p class="hero-summary">Somewhere in your city, someone planted a song.<br class="wide-break" /> Take a walk and discover what they wanted you to hear.</p>
      <div class="hero-actions">
        <AppStoreBadge />
        <NuxtLink to="/demo" class="button-app hero-secondary">Try it in your browser</NuxtLink>
      </div>
      <p class="hero-note">Free on the App Store<span class="note-sep"> · </span><span class="note-device">iPhone with iOS 26.2 or later</span></p>
      <div class="hero-badges">
        <!-- Product Hunt's own badge, copied from producthunt.com/posts/meadow-3/embed. -->
        <a class="ph-badge" href="https://www.producthunt.com/products/meadow-3?embed=true&utm_source=badge-featured&utm_medium=badge&utm_campaign=badge-meadow-3"
          target="_blank" rel="noopener noreferrer">
          <img src="https://api.producthunt.com/widgets/embed-image/v1/featured.svg?post_id=1258465&theme=light&t=1792213546560"
            alt="Meadow - Hidden songs on your walk, chosen by people, not algorithms | Product Hunt" width="250" height="54" />
        </a>
        <!-- MakerMap's badge, the markup its script at makermap.lol/badge/themeadowapp.js inserts. -->
        <a v-show="makerMapOk" class="makermap-badge" href="https://www.makermap.lol/themeadowapp" title="Connect with me on MakerMap"
          aria-label="Connect with me on MakerMap" target="_blank" rel="noopener noreferrer">
          <img src="https://www.makermap.lol/badge/themeadowapp.svg" alt="Connect with me on MakerMap" width="300" height="54" ref="makerMapImg" @load="makerMapOk = true" @error="makerMapOk = false" />
        </a>
        <span class="saascity-badge" v-html="saasCityBadge" />
        <!--
          MakerMap verifies the badge by finding its script tag in the page, so the
          line from makermap.lol ships as is. Its own badge lands in this hidden
          span; the one above is drawn with the page, so nothing shifts on load.
        -->
        <span class="makermap-script" aria-hidden="true" v-html="makerMapScript" />
      </div>
    </div>

    <div class="hero-stage">
      <!--
        Markers from the Figma marker system (Meadow/Markers, "00 · Hero board"
        and the 030 skins), exported as transparent WebP at 3x. They sprout in the way the app's
        markers enter the map (Figma 12 · Marker lifecycle), then idle.
      -->
      <div class="pins" aria-hidden="true">
        <span v-for="(pin, index) in pins" :key="pin.skin" class="pin" :class="[`pin-${pin.side}`, `pin-rank-${pin.rank}`]"
          :style="{ '--d': `${index * 90 + 250}ms`, '--w': `${pin.w}px`, '--r': `${pin.r}deg`, '--x': `${pin.x}px`, '--y': `${pin.y}px`,
            '--k': pin.ih / pin.iw, '--tx': pin.tx, '--ty': pin.ty }">
          <img :src="`/images/app/markers/hero-${pin.skin}.webp`" alt="" :width="pin.iw" :height="pin.ih" decoding="async" />
        </span>
      </div>
      <div class="phones">
        <HomePhone class="phone phone-left" screen="seed" sizes="(max-width: 767px) 0px, 260px"
          alt="A seed opened in Meadow: Harvest Moon by Neil Young, 22 pickups, 126 m away, with a note pinned by Meadow and two comments." />
        <HomePhone class="phone phone-right" screen="garden" sizes="(max-width: 767px) 0px, 260px"
          alt="The Garden in Meadow: a grid of album covers for every song collected on walks." />
        <HomePhone class="phone phone-center" screen="map" sizes="(max-width: 767px) 68vw, 330px" eager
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
  </section>
</template>

<style scoped>
.discovery-hero {
  position: relative;
  isolation: isolate;
  overflow: hidden;
  color: #fff;
  background: #6aa9d4;
  padding-top: 116px;
}

/* The meadow fills the hero; the phones stand in its lower half. */
.hero-scene { position: absolute; inset: 0; z-index: -2; }
.scene-wash {
  position: absolute; inset: 0;
  background: linear-gradient(180deg, #0a2a5a70 0%, #0a2a5a3d 32%, transparent 58%);
}

.hero-copy { position: relative; z-index: 3; display: grid; justify-items: center; text-align: center; padding: 0 24px; }
h1 {
  margin: 0;
  font-size: clamp(46px, 6.6vw, 86px);
  line-height: 0.98;
  font-weight: 700;
  letter-spacing: -0.03em;
  text-wrap: balance;
  text-shadow: 0 2px 30px #0f2f4a40;
}
.hero-summary {
  margin: 18px 0 0;
  font-size: clamp(16px, 1.5vw, 19px);
  line-height: 1.5;
  color: #ffffffeb;
  text-shadow: 0 1px 16px #0f2f4a55;
}
.hero-badges { display: flex; flex-wrap: wrap; justify-content: center; align-items: center; gap: 10px; margin-top: 22px; }
.ph-badge, .makermap-badge, .saascity-badge { display: block; line-height: 0; }
.ph-badge img, .makermap-badge img, .saascity-badge :deep(img) { display: block; height: 44px; filter: drop-shadow(0 6px 18px #0f2f4a33); }
.saascity-badge :deep(img) { width: auto; }
.ph-badge img { width: 204px; }
.makermap-badge img { width: 244px; border-radius: 9px; }
.makermap-script { display: none; }
.hero-actions { display: flex; flex-wrap: wrap; justify-content: center; align-items: center; gap: 12px; margin-top: 26px; }
.hero-actions .app-store-badge { box-shadow: 0 10px 30px #0f2f4a26; }
/* Paired with the App Store badge: same 52px height and corner radius. */
.hero-actions .button-app { min-width: 0; height: 52px; padding: 0 22px; border-radius: 9px; font-size: 16px; white-space: nowrap; }
/* The badge is the main action; the demo is the quieter second choice. */
.hero-actions .hero-secondary { color: #fff; border: 1.5px solid #ffffffb3; background: #ffffff24; backdrop-filter: blur(14px) saturate(140%); -webkit-backdrop-filter: blur(14px) saturate(140%); box-shadow: 0 10px 30px #0f2f4a1f; }
.hero-actions .hero-secondary:hover { background: #ffffff38; border-color: #fff; }
.hero-note { margin: 16px 0 0; text-wrap: balance; font-size: 14px; font-weight: 500; color: #fff; text-shadow: 0 1px 14px #0f2f4a8c; }

/* ---- Stage: phones, pins, the toast and the Lock Screen card ---- */
.hero-stage { position: relative; z-index: 1; width: min(1180px, 100%); height: 700px; margin: 28px auto 0; }
.phones { position: absolute; inset: 0; top: 12px; }
.phone { position: absolute; top: 0; left: 50%; filter: drop-shadow(0 30px 40px #0b2a1c47); }
/* Measured from the SpeakSilq reference: the centre phone upright and in
   front; the left one lower, turned -14deg and tucked behind; the right one
   higher, turned +14deg and tucked behind. Only the outer edges show. */
.phone-center { width: 330px; margin-left: -165px; z-index: 3; }
.phone-left { width: 300px; margin-left: -292px; top: 184px; transform: rotate(-14deg); z-index: 2; }
.phone-right { width: 300px; margin-left: 2px; top: 72px; transform: rotate(14deg); z-index: 2; }

.pins { position: absolute; inset: 0; z-index: 4; pointer-events: none; }
.pin {
  --sw: calc(var(--w) * var(--scale, 1));
  position: absolute; width: var(--sw); top: calc(var(--y) - var(--ty) * var(--k) * var(--sw));
  rotate: var(--r, 0deg); transform-origin: calc(var(--tx) * 100%) calc(var(--ty) * 100%);
  animation: sprout 620ms cubic-bezier(0.34, 1.56, 0.64, 1) var(--d) both;
}
.pin-left { left: calc(var(--x) - var(--tx) * var(--sw)); }
.pin-right { right: calc(var(--x) - (1 - var(--tx)) * var(--sw)); }
.pin img { display: block; width: 100%; height: auto; filter: drop-shadow(0 12px 16px #0b2a1c2e); animation: idle 5.5s ease-in-out calc(var(--d) + 700ms) infinite alternate; }
@keyframes sprout { from { transform: translateY(24px) scale(0); opacity: 0; } to { transform: none; opacity: 1; } }
@keyframes idle { from { transform: translateY(0) rotate(-1.5deg); } to { transform: translateY(-8px) rotate(1.5deg); } }
@media (prefers-reduced-motion: reduce) { .pin, .pin img { animation: none; } }

/* Two classes deep so this width beats the glass host's own `width: 100%`
   whatever order the stylesheets load in; otherwise the card paints at the
   full stage width for a moment on load. */
/* Fixed size: the pre-hydration pane and the live glass measure their
   content a few pixels apart, so a content-sized card twitched on load. */
.hero-stage .hero-toast { position: absolute; z-index: 4; width: 314px; height: 60px; box-sizing: border-box; left: calc(50% - 560px); top: 230px; transform: rotate(-3deg); }
.toast-body { display: flex; align-items: center; gap: 12px; padding: 12px 18px 12px 14px; color: #0e130f; text-align: left; }
.toast-body strong { display: block; font-size: 15px; font-weight: 600; }
.toast-body span { display: block; font-size: 13px; color: #3c4740; margin-top: 1px; }
.hero-activity { position: absolute; z-index: 4; left: calc(50% + 250px); top: 250px; transform: rotate(-4deg); }

.hero-fade {
  position: absolute; left: 0; right: 0; bottom: 0; height: 110px; z-index: 5; pointer-events: none;
  background: linear-gradient(180deg, transparent 0%, color-mix(in srgb, var(--background) 75%, transparent) 60%, var(--background) 100%);
}
.motion-toggle {
  position: absolute; right: 28px; bottom: 130px; z-index: 6;
  width: 36px; height: 36px; display: grid; place-items: center;
  color: #fff; border: 1px solid #ffffff70; border-radius: 50%; background: #ffffff1f; backdrop-filter: blur(12px);
}

@media (max-width: 1080px) {
  .hero-stage .hero-toast { left: 2%; top: 420px; }
  .hero-activity { left: auto; right: 1%; top: 380px; }
  /* The two cards sit over the outer pair at this width; keep the middle pair. */
  .pin-rank-0, .pin-rank-2 { display: none; }
}

@media (max-width: 767px) {
  .hero-badges { gap: 8px; }
  .saascity-badge :deep(img) { height: 40px; }
  .ph-badge img { width: 185px; height: 40px; }
  .makermap-badge img { width: 222px; height: 40px; border-radius: 8px; }
  .discovery-hero { padding-top: 100px; }
  .wide-break { display: none; }
  .note-sep { display: none; }
  .note-device { display: block; }
  .hero-summary { max-width: 30ch; }
  .hero-actions { display: grid; grid-template-columns: 1fr; justify-items: center; width: 100%; max-width: 360px; }
  .hero-stage { height: 520px; margin-top: 28px; }
  .phone-left { display: none; }
  /* One phone, centred: two at this width crowded each other and the edge. */
  .phone-right { display: none; }
  .phone-center { width: min(68vw, 280px); margin-left: calc(min(68vw, 280px) / -2); }
  .hero-stage .hero-toast { display: none; }
  /* One mirrored pair beside the single phone. */
  .pin { --scale: 0.74; --x: 30px !important; --y: 250px !important; }
  .pin-rank-0 { display: block; }
  .pin-rank-1, .pin-rank-2 { display: none; }
  .hero-activity { left: 50%; right: auto; top: 330px; transform: translateX(-50%) rotate(-2deg) scale(0.86); transform-origin: top center; }
  .hero-fade { height: 90px; }
  .motion-toggle { right: 14px; bottom: 100px; }
}
@media (max-width: 380px) {
  h1 { font-size: clamp(34px, 11.8vw, 42px); }
  .hero-stage { height: 470px; }
}
</style>
