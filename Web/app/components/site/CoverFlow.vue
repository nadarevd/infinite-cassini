<script setup lang="ts">
/**
 * The App Store header's album carousel, moving. Covers stand either side of
 * whatever sits in the default slot, over a ruler of planting dates. The slot
 * is given the album whose turn it is, so the phone can be playing it. Click a
 * cover to bring it to the middle, drag or swipe the row, or use the arrow keys.
 */
import { ALBUMS } from '~/site/albums'

/** `hold`: stay on the first song, while the phone in the middle is still a picture of it. */
const props = defineProps<{ hold?: boolean }>()

const REACH = 6
/** The outer covers wait for the page to wake up, so the phone's picture isn't queueing behind them. */
const awake = ref(false)
onMounted(() => { awake.value = true })
const { root, running, reduced } = useSceneLoop(0.2)
const at = ref(ALBUMS.length)
const START = ALBUMS.length
let timer: ReturnType<typeof setInterval> | undefined
function run() {
  clearInterval(timer)
  if (running.value && !held.value && !hovering.value && !props.hold) timer = setInterval(() => { at.value++ }, 3400)
}
const held = ref(false)
const hovering = ref(false)
watch([running, held, hovering, () => props.hold], run)
function bring(slot: number) { if (!dragged) { at.value = slot; run() } }

/** How far the row has been pulled, in covers. Under half a cover either way. */
const pull = ref(0)
let grab: { x: number; at: number; step: number } | null = null
let dragged = false
function down(e: PointerEvent) {
  if (e.button) return
  const card = (e.currentTarget as HTMLElement).querySelector<HTMLElement>('.flow-card')
  grab = { x: e.clientX, at: at.value, step: (card?.offsetWidth || 300) * 0.8 }
  dragged = false
}
function move(e: PointerEvent) {
  if (!grab) return
  const by = (grab.x - e.clientX) / grab.step
  if (!dragged) {
    if (Math.abs(grab.x - e.clientX) < 6) return
    dragged = true
    held.value = true
    ;(e.currentTarget as HTMLElement).setPointerCapture(e.pointerId)
  }
  at.value = Math.round(grab.at + by)
  pull.value = grab.at + by - at.value
}
function up() { grab = null; held.value = false; pull.value = 0 }
function key(e: KeyboardEvent) {
  if (e.key !== 'ArrowLeft' && e.key !== 'ArrowRight') return
  e.preventDefault()
  dragged = false
  bring(at.value + (e.key === 'ArrowLeft' ? -1 : 1))
}
onBeforeUnmount(() => clearInterval(timer))

const mod = (n: number, m: number) => ((n % m) + m) % m
/** One extra each side, so a cover fades in and out past the edge. */
const cards = computed(() => Array.from({ length: REACH * 2 + 1 }, (_, i) => {
  const slot = at.value + i - REACH
  const d = i - REACH - pull.value
  return { slot, d, now: i === REACH, far: Math.abs(d), src: ALBUMS[mod(slot, ALBUMS.length)]!.art.replaceAll('{s}', '600') }
}))
const song = computed(() => ALBUMS[mod(at.value, ALBUMS.length)]!)
const MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec']
/** The first slot is 19 October, the date on the App Store art; each slot is a week. */
function date(slot: number) {
  const d = new Date(Date.UTC(2026, 9, 19 + (slot - START) * 7))
  return `${MONTHS[d.getUTCMonth()]} ${d.getUTCDate()}`
}
function style(d: number, far: number) {
  const side = Math.sign(d)
  // Between the middle and the first place either side, everything eases in.
  const near = Math.min(1, far)
  const x = side * (near * 1.08 + Math.max(0, far - 1) * 0.72)
  return {
    transform: `translate3d(calc(var(--s) * ${x}), 0, calc(var(--s) * ${-0.5 + near * 0.38})) rotateY(${-side * near * 46}deg) scale(${0.52 + near * 0.48})`,
    zIndex: 20 - Math.round(far),
    // The centre belongs to the phone: a cover shrinks to pass behind it.
    opacity: far >= REACH - 0.5 ? 0 : far < 0.2 ? 0 : 1,
    pointerEvents: far < 0.5 ? 'none' as const : undefined,
  }
}
</script>

<template>
  <div ref="root" class="flow" :class="{ still: reduced, held }" tabindex="0" role="group" aria-label="Albums. Use the left and right arrow keys to change the song on the phone." @keydown="key">
    <div class="flow-scene" aria-hidden="true" @pointerdown="down" @pointermove="move" @pointerup="up" @pointercancel="up"
      @pointerover="hovering = $event.pointerType === 'mouse'" @pointerleave="hovering = false">
      <div v-for="c in cards" :key="c.slot" class="flow-card" :class="{ mid: c.now }" :style="style(c.d, c.far)" @click="bring(c.slot)">
        <img class="flow-cover" :src="awake || c.far < 3 ? c.src : undefined" alt="" draggable="false" width="600" height="600" decoding="async" :fetchpriority="c.far > 1 ? 'low' : undefined" crossorigin="anonymous">
        <img class="flow-reflection" :src="awake || c.far < 3 ? c.src : undefined" alt="" draggable="false" width="600" height="600" decoding="async" :fetchpriority="c.far > 1 ? 'low' : undefined" crossorigin="anonymous">
      </div>
    </div>
    <div class="flow-centre"><slot :song="song" /></div>
    <div class="flow-ruler" aria-hidden="true">
      <span v-for="c in cards" :key="c.slot" class="flow-week" :style="{ transform: `translateX(calc(-50% + var(--week) * ${c.d}))` }">
        <span class="flow-date" :class="{ now: c.now }">{{ date(c.slot) }}</span>
      </span>
      <span class="flow-planted">planted</span>
    </div>
  </div>
</template>

<style scoped>
.flow { --s: clamp(170px, min(21vw, 32svh), 340px); --week: clamp(120px, 15.5vw, 260px); position: relative; }
.flow-scene { position: absolute; inset: 0; perspective: calc(var(--s) * 4.2); perspective-origin: 50% 43%; touch-action: pan-y; user-select: none; }
.flow:focus { outline: none; }
.flow:focus-visible .flow-date.now { outline: 3px solid #fff; outline-offset: 3px; }
.flow-card {
  cursor: pointer;
  position: absolute; left: 50%; top: 43%; width: var(--s); height: var(--s);
  margin: calc(var(--s) / -2) 0 0 calc(var(--s) / -2);
  transition: transform 900ms cubic-bezier(0.3, 0.9, 0.25, 1), opacity 200ms ease;
}
/* Only gone once it is behind the phone. */
.flow-card.mid { transition: transform 900ms cubic-bezier(0.3, 0.9, 0.25, 1), opacity 100ms 420ms; }
.still .flow-card, .held .flow-card, .held .flow-card.mid, .held .flow-week { transition: none; }
.held .flow-card { cursor: grabbing; }
.flow-cover { background: #0a5a2b; transition: transform 380ms cubic-bezier(0.3, 1.5, 0.5, 1); }
@media (hover: hover) { .flow:not(.held, .still) .flow-card:hover .flow-cover { transform: translateY(-5%) scale(1.03); } }
.flow-card img { position: absolute; inset: 0; width: 100%; height: 100%; display: block; box-shadow: 0 30px 70px rgb(0 34 15 / 0.4); }
.flow-card .flow-reflection {
  top: 100%; transform: scaleY(-1); opacity: 0.3; box-shadow: none;
  -webkit-mask-image: linear-gradient(to top, #000, transparent 42%); mask-image: linear-gradient(to top, #000, transparent 42%);
}
.flow-centre { position: absolute; inset: 0; z-index: 2; pointer-events: none; }
.flow-centre > :deep(*) { pointer-events: auto; }
.flow-ruler {
  position: absolute; inset: auto 0 0; height: 96px; z-index: 3; overflow: hidden; pointer-events: none;
  color: rgb(255 255 255 / 0.85); font-size: 15px; font-weight: 500;
}
/* Each week carries its own ticks, so the ruler travels with its dates. */
.flow-week { position: absolute; left: 50%; top: 0; width: var(--week); height: 100%; text-align: center; transition: transform 900ms cubic-bezier(0.3, 0.9, 0.25, 1);
  background:
    repeating-linear-gradient(90deg, rgb(255 255 255 / 0.6) 0 2px, transparent 2px calc(var(--week) / 2)) 0 0 / 100% 16px no-repeat,
    repeating-linear-gradient(90deg, rgb(255 255 255 / 0.32) 0 1px, transparent 1px calc(var(--week) / 14)) 0 5px / 100% 9px no-repeat; }
.flow-date { display: inline-block; margin-top: 44px; padding: 6px 14px; border: 2px solid transparent; border-radius: 999px; white-space: nowrap; transition: color 400ms, border-color 400ms; }
.still .flow-week, .still .flow-date { transition: none; }
.flow-date.now { color: #ffc94d; border-color: #ffc94d; font-weight: 600; }
.flow-planted { position: absolute; left: 50%; top: 0; transform: translateX(-50%) rotate(-7deg); color: #fff; font: 700 44px/1 Caveat, cursive; }
@media (max-width: 720px) { .flow-date { font-size: 13px; padding: 5px 11px; } .flow-planted { font-size: 38px; } }
</style>
