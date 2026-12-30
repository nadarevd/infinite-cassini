<script setup lang="ts">
/**
 * Something told as a walk: what Meadow does, unless a page brings its own stops. Scrolling moves the blue dot down a dotted
 * route, the same one the footer walks. Each stop is a planted seed; reaching
 * it brings its words forward and turns the phone to that part of the app.
 */
import PhoneStage, { type StagePhone } from '~/components/site/PhoneStage.vue'
import type { Album } from '~/site/albums'
import type { ScreenName } from '~/site/screens'

export interface WalkStop { screen: ScreenName; skin: string; title: string; text: string }

/** `songs`: the one on the phone at most stops, and the one it plays at the second. */
const { songs, stops: STEPS = [
  { screen: 'map', skin: 'glossy', title: 'Find songs nearby', text: 'Seeds show up on the map as you get close. Tap one inside your circle to hear it.' },
  { screen: 'playing', skin: 'sparkle', title: 'Hear it where it was left', text: 'Get within 50 metres and the song opens up, with whoever planted it.' },
  { screen: 'garden', skin: 'cherry', title: 'Keep what you find', text: 'Collect a song and it lives in your Garden for good.' },
  { screen: 'feed', skin: 'metallic', title: 'Hear what locals left', text: 'See what people around your city are planting and talking about.' },
] } = defineProps<{ songs: [Album, Album]; stops?: WalkStop[] }>()

const active = ref(0)
const phones = computed<StagePhone[]>(() => [
  { screen: STEPS[active.value]!.screen, from: { ry: -Math.PI }, pose: { ry: 0.3, rx: 0.05, rz: -0.045 }, delay: 0.35 },
])

const list = ref<HTMLOListElement>()
const route = ref<SVGPathElement>()
const size = ref({ w: 0, h: 0 })
const seeds = ref<{ x: number; y: number }[]>([])
const dot = ref({ x: 0, y: 0 })
const walked = ref(0)
const total = ref(1)

/** Bends out to the left between stops and comes back beside each one. */
const d = computed(() => {
  const at = seeds.value
  if (!at.length) return ''
  const { w, h } = size.value
  let out = `M${w * 0.5} 0`
  let from = { x: w * 0.5, y: 0 }
  const leg = (to: { x: number; y: number }, bend: number) => {
    const mid = { x: w * bend, y: (from.y + to.y) / 2 }
    const q = (to.y - from.y) / 4
    out += ` C${from.x} ${from.y + q} ${mid.x} ${mid.y - q} ${mid.x} ${mid.y} S${to.x} ${to.y - q} ${to.x} ${to.y}`
    from = to
  }
  at.forEach((p, i) => leg(p, i % 2 ? 0.3 : 0.14))
  leg({ x: w * 0.5, y: h }, 0.3)
  return out
})

function measure() {
  const el = list.value
  if (!el) return
  const w = parseFloat(getComputedStyle(el).paddingLeft)
  size.value = { w, h: el.offsetHeight }
  seeds.value = [...el.querySelectorAll<HTMLElement>('h3')].map(t => ({ x: w * (w < 150 ? 0.46 : 0.66), y: t.offsetTop + Math.min(t.offsetHeight / 2, 40) + 26 }))
  nextTick(() => { total.value = route.value?.getTotalLength() || 1; follow() })
}

let raf = 0
function follow() {
  raf = 0
  const el = list.value
  const path = route.value
  if (!el || !path || !seeds.value.length) return
  // The walker keeps to the middle of whatever the phone leaves free.
  const line = window.innerHeight * (window.innerWidth <= 860 ? 0.77 : 0.54)
  const y = Math.min(size.value.h, Math.max(0, line - el.getBoundingClientRect().top))
  // The route only ever goes down, so its length can be searched by height.
  let lo = 0
  let hi = total.value
  for (let i = 0; i < 16; i++) {
    const mid = (lo + hi) / 2
    if (path.getPointAtLength(mid).y < y) lo = mid
    else hi = mid
  }
  const p = path.getPointAtLength(lo)
  dot.value = { x: p.x, y: p.y }
  walked.value = lo
  let now = 0
  seeds.value.forEach((s, i) => { if (y >= s.y - window.innerHeight * 0.16) now = i })
  active.value = now
}
const onScroll = () => { if (!raf) raf = requestAnimationFrame(follow) }

let sizer: ResizeObserver | undefined
onMounted(() => {
  sizer = new ResizeObserver(measure)
  sizer.observe(list.value!)
  window.addEventListener('scroll', onScroll, { passive: true })
})
onBeforeUnmount(() => {
  sizer?.disconnect()
  cancelAnimationFrame(raf)
  window.removeEventListener('scroll', onScroll)
})
</script>

<template>
  <div class="walk-grid">
    <PhoneStage class="walk-phone" :phones="phones" :song="songs[active === 1 ? 1 : 0]" :fit-width="9.6" :fit-height="17"
      :label="`Meadow on an iPhone: ${STEPS[active]!.title}`" />
    <ol ref="list" class="steps">
      <svg v-if="d" class="route" :width="size.w" :height="size.h" aria-hidden="true">
        <path ref="route" :d="d" class="ahead" />
        <path :d="d" class="behind" :stroke-dasharray="`${walked} ${total + 10}`" />
        <circle :cx="dot.x" :cy="dot.y" r="34" class="reach" />
        <image v-for="(s, i) in seeds" :key="i" :href="`/images/app/markers/marker-${STEPS[i]!.skin}-lg.webp`"
          class="seed" :class="{ here: i === active, passed: i < active }" :x="s.x - 36" :y="s.y - 90" width="72" height="90" preserveAspectRatio="xMidYMax meet" />
        <circle :cx="dot.x" :cy="dot.y" r="10" class="you" />
      </svg>
      <li v-for="(s, i) in STEPS" :key="s.screen" :class="{ on: i === active }">
        <h3 class="shout">{{ s.title }}</h3>
        <p>{{ s.text }}</p>
      </li>
    </ol>
  </div>
</template>

<style scoped>
.walk-grid { display: grid; grid-template-columns: minmax(0, 1fr) minmax(0, 1.2fr); gap: clamp(8px, 2vw, 32px); align-items: start; }
.walk-phone { position: sticky; top: max(24px, calc(50svh - 390px)); height: min(780px, 100svh - 48px); }
.steps { --gutter: 190px; position: relative; list-style: none; margin: 0; padding: 0 0 0 var(--gutter); }
.route { position: absolute; left: 0; top: 0; overflow: visible; pointer-events: none; }
.route path { fill: none; stroke: #007aff; stroke-linecap: round; }
.ahead { stroke-width: 5; stroke-opacity: 0.35; stroke-dasharray: 0.1 14; }
.behind { stroke-width: 6; }
.reach { fill: #007aff; fill-opacity: 0.13; stroke: #007aff; stroke-opacity: 0.35; }
.you { fill: #007aff; stroke: #fff; stroke-width: 4; }
.seed { transform-box: fill-box; transform-origin: 50% 100%; transform: scale(0.72); transition: transform 520ms cubic-bezier(0.3, 1.8, 0.5, 1); }
.seed.passed { transform: scale(0.85); }
.seed.here { transform: scale(1.25); }
.steps li { min-height: 76svh; display: flex; flex-direction: column; justify-content: center; opacity: 0.22; transition: opacity 420ms ease; }
.steps li.on { opacity: 1; }
.steps h3 { max-width: 9em; font-size: clamp(1.4rem, 2.1vw, 1.9rem); line-height: 0.96; color: #00421d; }
.steps p { max-width: 24em; margin: 20px 0 0; font-size: clamp(18px, 1.5vw, 21px); line-height: 1.5; color: #24402f; text-wrap: pretty; }
@media (max-width: 860px) {
  .walk-grid { grid-template-columns: minmax(0, 1fr); }
  /* Stays put while the walk passes under it. */
  .walk-phone { top: 0; z-index: 1; height: 54svh; margin-inline: -24px; background: linear-gradient(#f9fdfa 92%, transparent); }
  .steps { --gutter: 104px; margin-left: -20px; }
  .seed { transform: scale(0.6); }
  .seed.passed { transform: scale(0.7); }
  .seed.here { transform: scale(0.95); }
  .steps li { min-height: 46svh; }
  .steps h3 { font-size: 1.3rem; }
  .steps p { margin-top: 12px; font-size: 16px; }
}
@media (prefers-reduced-motion: reduce) { .seed, .steps li { transition: none; } }
</style>
