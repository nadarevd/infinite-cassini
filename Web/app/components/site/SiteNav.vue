<script setup lang="ts">
/**
 * The top bar. See-through at the top of a page, then solid deep green, so it
 * reads over every section. It steps out of the way while you scroll down and
 * comes back as soon as you scroll up. On a phone the links fill the screen.
 * On a wide screen the same lettering runs small and light, thickens under the
 * pointer, and the walker's dot goes to wherever you point.
 */
import GetMeadow from '~/components/site/GetMeadow.vue'

defineProps<{ tone: 'green' | 'light' }>()

const LINKS = [
  { label: 'Home', to: '/' },
  { label: 'Try the demo', to: '/demo' },
  { label: 'Pricing', to: '/pricing' },
  { label: 'Resources', to: '/resources' },
]
const route = useRoute()
const open = ref(false)
const solid = ref(false)
const away = ref(false)
const toggle = ref<HTMLButtonElement>()
const row = ref<HTMLElement>()
const dot = ref({ x: 0, on: false })
/** Send the dot to a link, or home to the current page's link when there is none. */
function walkTo(el?: EventTarget | null) {
  const link = (el as HTMLElement | null) ?? row.value?.querySelector<HTMLElement>('.router-link-active')
  dot.value = link ? { x: link.offsetLeft + link.offsetWidth / 2, on: true } : { ...dot.value, on: false }
}
const goHome = () => walkTo()
let last = 0
let raf = 0
function measure() {
  raf = 0
  const y = Math.max(0, window.scrollY)
  solid.value = y > 40
  if (Math.abs(y - last) > 6) { away.value = y > last && y > 300; last = y }
}
const onScroll = () => { if (!raf) raf = requestAnimationFrame(measure) }
function close() { if (open.value) { open.value = false; toggle.value?.focus() } }
const onKey = (e: KeyboardEvent) => { if (e.key === 'Escape') close() }
let wide: MediaQueryList | undefined
const onWide = () => { if (wide?.matches) open.value = false }
watch(() => route.fullPath, () => { open.value = false; nextTick(goHome) })
watch(open, (on) => { document.documentElement.style.overflow = on ? 'hidden' : '' })
onMounted(() => {
  last = window.scrollY
  measure()
  goHome()
  // The lettering arrives after the page does, and changes how wide the links are.
  document.fonts.ready.then(goHome)
  window.addEventListener('resize', goHome)
  window.addEventListener('scroll', onScroll, { passive: true })
  window.addEventListener('keydown', onKey)
  wide = window.matchMedia('(min-width: 981px)')
  wide.addEventListener('change', onWide)
})
onBeforeUnmount(() => {
  cancelAnimationFrame(raf)
  window.removeEventListener('scroll', onScroll)
  window.removeEventListener('resize', goHome)
  window.removeEventListener('keydown', onKey)
  wide?.removeEventListener('change', onWide)
  document.documentElement.style.overflow = ''
})
</script>

<template>
  <a class="skip" href="#main">Skip to content</a>
  <header class="top" :class="[tone, { solid: solid || open, away: away && !open }]">
    <div class="wrap bar">
      <NuxtLink to="/" class="logo" aria-label="Meadow home" />
      <nav ref="row" class="links" aria-label="Main navigation" @mouseleave="goHome" @focusout="goHome">
        <NuxtLink v-for="l in LINKS" :key="l.to" :to="l.to" :data-label="l.label" @mouseenter="walkTo($event.currentTarget)" @focus="walkTo($event.currentTarget)"><span>{{ l.label }}</span></NuxtLink>
        <i class="dot" :class="{ on: dot.on }" :style="{ '--x': `${dot.x}px` }" aria-hidden="true" />
      </nav>
      <GetMeadow class="cta" />
      <button ref="toggle" type="button" class="toggle" :aria-expanded="open" aria-controls="site-menu" :aria-label="open ? 'Close menu' : 'Open menu'" @click="open = !open">
        <span :class="{ x: open }" aria-hidden="true" />
      </button>
    </div>
    <Transition name="menu">
      <nav v-if="open" id="site-menu" class="menu" aria-label="Main navigation">
        <NuxtLink v-for="(l, i) in LINKS" :key="l.to" :to="l.to" class="shout" :style="{ '--i': i }" @click="open = false">{{ l.label }}</NuxtLink>
      </nav>
    </Transition>
  </header>
</template>

<style scoped>
.skip { position: fixed; left: 12px; top: -80px; z-index: 60; padding: 12px 18px; border-radius: 10px; background: #fff; color: #00421d; font-weight: 600; }
.skip:focus { top: 12px; }
.top { position: fixed; inset: 0 0 auto; z-index: 50; color: #fff; transition: transform 320ms cubic-bezier(0.3, 0.9, 0.3, 1), background 240ms; }
.top.light:not(.solid) { color: var(--deep); }
.top.solid { background: var(--deep); --cta: #4ddb80; --cta-ink: #00290f; }
.top.away:not(:focus-within) { transform: translateY(-110%); }
.bar { position: relative; z-index: 2; display: grid; grid-template-columns: 1fr auto 1fr; align-items: center; gap: 16px; height: 76px; }
/* A mask, so the one file takes the bar's own colour. */
.cta { justify-self: end; }
.logo { width: 146px; height: 34px; background: currentColor; -webkit-mask: url(/meadow-logo.svg) 0 50% / contain no-repeat; mask: url(/meadow-logo.svg) 0 50% / contain no-repeat; }
.links { position: relative; display: flex; gap: 6px; }
.links a { display: grid; justify-items: center; padding: 14px 13px; color: inherit; font: 560 13.5px/1.2 "Archivo Variable", "Arial Black", sans-serif; font-stretch: 125%; letter-spacing: -0.01em; text-transform: uppercase; white-space: nowrap; text-decoration: none; }
.links a > span, .links a::after { grid-area: 1 / 1; }
.links a > span { transition: font-weight 260ms ease-out; }
/* Holds the width of the thick lettering, so nothing shifts when a link thickens. */
.links a::after { content: attr(data-label) / ''; font-weight: 900; visibility: hidden; }
.links a:hover > span, .links a:focus-visible > span, .links a.router-link-active > span { font-weight: 900; }
/* You are here, the way the app's map says it. */
.dot { position: absolute; left: -5px; bottom: 0; width: 10px; height: 10px; border: 2px solid #fff; border-radius: 50%; background: var(--walk); box-shadow: 0 1px 4px rgb(0 25 10 / 0.35); pointer-events: none; opacity: 0; transform: translateX(var(--x)) scale(0); transition: opacity 160ms, transform 200ms; }
.dot.on { opacity: 1; transform: translateX(var(--x)); transition: opacity 160ms, transform 420ms cubic-bezier(0.3, 1.25, 0.5, 1); }
.links a:focus-visible, .logo:focus-visible, .toggle:focus-visible { outline: 3px solid var(--gold); outline-offset: 2px; border-radius: 8px; }
.toggle { display: none; width: 44px; height: 44px; margin-right: -10px; padding: 0; border: 0; background: none; color: inherit; cursor: pointer; }
.toggle span, .toggle span::after { display: block; width: 24px; height: 3px; margin: auto; border-radius: 2px; background: currentColor; transition: transform 260ms, margin 260ms; }
.toggle span { transform: translateY(-4px); }
.toggle span::after { content: ''; transform: translateY(8px); }
.toggle span.x { transform: rotate(45deg); }
.toggle span.x::after { transform: rotate(-90deg); }
.menu { display: none; }
@media (max-width: 980px) {
  .bar { display: flex; gap: 8px; height: 68px; }
  .logo { margin-right: auto; width: 120px; height: 28px; }
  .links { display: none; }
  .toggle { display: block; }
  .menu { position: fixed; inset: 0; z-index: 1; height: 100dvh; padding: 110px 24px 40px; display: flex; flex-direction: column; gap: 26px; overflow-y: auto; background: var(--deep); }
  .menu a { color: #fff; font-size: clamp(1.9rem, 10.4vw, 3.2rem); text-decoration: none; }
  .menu a.router-link-active { color: var(--mint); }
  .menu-enter-active { transition: opacity 200ms; }
  .menu-enter-active a { transition: transform 460ms calc(var(--i) * 50ms) cubic-bezier(0.3, 1.2, 0.4, 1); }
  .menu-leave-active { transition: opacity 140ms; }
  .menu-enter-from, .menu-leave-to { opacity: 0; }
  .menu-enter-from a { transform: translateY(40px); }
}
@media (prefers-reduced-motion: reduce) { .top, .links a > span, .dot, .toggle span, .menu a { transition: none !important; } }
</style>
