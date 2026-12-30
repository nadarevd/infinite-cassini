<script setup lang="ts">
/**
 * The footer. On the home page it opens with a twelve-second walk round the
 * block, picking up songs (SeedWalk). The map is OpenFreeMap in our demo style's natural
 * colours, drawn at 2x and centred on the route at (990, 350).
 */
import SeedWalk from '~/components/SeedWalk.vue'

// SaaSCity checks for this exact markup in the server's response.
const saasCityBadge = `<a href="https://saascity.io" target="_blank" rel="noopener">
  <img src="https://saascity.io/badges/featured-dark.svg" alt="Featured on SaaSCity" width="150" height="54" />
</a>`

withDefaults(defineProps<{ walk?: boolean }>(), { walk: true })

/** The map is the heaviest picture on the site and the last thing on the page, so it waits. */
const map = ref<HTMLElement>()
const near = ref(false)
let watcher: IntersectionObserver | undefined
watch(map, (el) => {
  watcher?.disconnect()
  if (!el || near.value) return
  watcher = new IntersectionObserver(([entry]) => {
    if (!entry?.isIntersecting) return
    near.value = true
    watcher?.disconnect()
  }, { rootMargin: '2000px 0px' })
  watcher.observe(el)
}, { flush: 'post' })
onBeforeUnmount(() => watcher?.disconnect())

const streets: [number, number][] = [
  [884, 271], [1045, 227], [1070, 307], [1096, 392],
  [992, 422], [934, 437], [909, 356],
]
const nearby = [
  { skin: 'vinyl', x: 702, y: 373 },
  { skin: 'glossy', x: 1200, y: 251 },
  { skin: 'metallic', x: 1320, y: 399 },
  { skin: 'cherry', x: 779, y: 531 },
  { skin: 'vinyl', x: 1160, y: 543 },
]
</script>

<template>
  <footer class="foot">
    <section v-if="walk" class="walk" aria-labelledby="walk-title">
      <div class="walk-copy">
        <h2 id="walk-title" class="shout"><span class="leaf">What song</span> would you leave here?</h2>
        <AppStoreBadge :height="56" />
        <p>Free on iPhone. Collect as many songs as you like.</p>
      </div>
      <div ref="map" class="map">
        <svg viewBox="-310 -30 2600 760" class="scene" focusable="false" aria-hidden="true">
          <image :href="near ? '/images/site/toronto-walk.webp' : undefined" x="-310" y="-30" width="2600" height="760" />
          <image v-for="pin in nearby" :key="pin.x" :href="`/images/app/markers/marker-${pin.skin}-sm.webp`"
            :x="pin.x - 23" :y="pin.y - 58" width="46" height="58" />
          <SeedWalk :route="streets" :stops="[1, 3, 5]" />
        </svg>
        <small class="credit">
          <a href="https://openfreemap.org/">OpenFreeMap</a> · <a href="https://openmaptiles.org/">© OpenMapTiles</a> ·
          <a href="https://www.openstreetmap.org/copyright">© OpenStreetMap contributors</a>
        </small>
      </div>
    </section>
    <div class="links">
      <div class="about">
        <NuxtLink to="/" aria-label="Meadow home"><img src="/meadow-logo.svg" alt="Meadow" width="154" height="36"></NuxtLink>
        <p>An iOS app for leaving songs in real places.</p>
        <a href="mailto:support@plantasong.com">Say hello</a>
        <span v-if="walk" class="saascity" v-html="saasCityBadge" />
      </div>
      <nav aria-label="Footer company links"><h3>Meadow</h3><NuxtLink to="/">Home</NuxtLink><NuxtLink to="/pricing">Pricing</NuxtLink><NuxtLink to="/resources">Contact</NuxtLink></nav>
      <nav aria-label="Footer product links"><h3>Explore</h3><NuxtLink to="/demo">Try the demo</NuxtLink><NuxtLink to="/examples">Ways to wander</NuxtLink><NuxtLink to="/resources">Questions &amp; answers</NuxtLink><a v-bind="DISCORD_LINK_ATTRS">Discord community</a></nav>
    </div>
    <div class="legal">
      <span>Album covers and previews come from Apple Music. Meadow isn’t affiliated with these artists.</span>
      <span class="legal-links"><NuxtLink to="/privacy">Privacy Policy</NuxtLink><NuxtLink to="/terms">Terms of Use</NuxtLink></span>
    </div>
  </footer>
</template>

<style scoped>
.foot { position: relative; margin-top: -1px; background: #000; color: #fff; }
.walk { background: #fff; color: #0b2a17; }
.walk-copy { width: min(1180px, 100% - 48px); margin-inline: auto; padding: 24px 0 clamp(40px, 4vw, 56px); display: grid; justify-items: center; gap: 26px; text-align: center; }
.walk .shout { max-width: 15em; font-size: var(--t-section); color: #00421d; }
.leaf { color: #0a9c41; }
.walk-copy p { text-wrap: balance; margin: -10px 0 0; font-size: 17px; color: #40594a; }
.map { position: relative; overflow: hidden; height: clamp(440px, 46vw, 660px); background: #f4f2ee; }
/* The walked block sits in the middle at any width. */
.scene { position: absolute; width: max(3380px, 100vw); max-width: none; top: 50%; left: 50%; transform: translate(-50%, -50%); }
.credit { position: absolute; right: 0; bottom: 0; padding: 4px 8px; background: rgb(255 255 255 / 0.8); font-size: 11px; color: #55524c; }
.links { width: min(1180px, 100% - 48px); margin-inline: auto; padding: 72px 0 48px; display: grid; grid-template-columns: 1.6fr 1fr 1fr; gap: 32px; }
.about p { margin: 18px 0; color: rgb(255 255 255 / 0.7); font-size: 15px; }
nav { display: grid; justify-items: start; align-content: start; gap: 12px; }
h3 { margin: 0 0 4px; font-size: 16px; font-weight: 600; }
.saascity { display: block; margin-top: 22px; line-height: 0; }
.saascity :deep(img) { width: auto; height: 44px; }
.links a:not([aria-label]) { font-size: 15px; color: rgb(255 255 255 / 0.75); }
.foot a:hover { color: #4ddb80; }
.legal { width: min(1180px, 100% - 48px); margin-inline: auto; padding: 22px 0 34px; border-top: 1px solid rgb(255 255 255 / 0.14); display: flex; flex-wrap: wrap; justify-content: space-between; gap: 12px 32px; font-size: 13px; color: rgb(255 255 255 / 0.6); }
.legal-links { display: flex; gap: 22px; }
@media (max-width: 860px) {
  .scene { width: 2860px; }
  .links { grid-template-columns: 1fr 1fr; }
  .about { grid-column: 1 / -1; }
}
</style>
