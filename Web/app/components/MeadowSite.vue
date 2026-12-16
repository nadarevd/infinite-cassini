<script setup lang="ts">
import { ArrowRight, Menu, X } from '@lucide/vue'
import MeadowFooter from '~/components/MeadowFooter.vue'
import { CTA_URL } from '~/utils/appStore'
import '@fontsource/inter/400.css'
import '@fontsource/inter/500.css'
import '@fontsource/inter/700.css'
const mobileMenuOpen = ref(false)
const route = useRoute()
const links = [
  { label: 'Home', to: '/' },
  { label: 'How does it work?', to: '/product' },
  { label: 'Pricing', to: '/pricing' },
  { label: 'Resources', to: '/resources' },
  { label: 'Team', to: '/team' },
  { label: 'Try it out now', to: CTA_URL, external: true },
]
watch(() => route.fullPath, () => { mobileMenuOpen.value = false })

/* The shell wraps both the toggle and the drawer, so a pointerdown anywhere
   inside it is menu business and left alone — that also stops an outside-close
   from racing the toggle's own click and reopening the menu. */
const headerShell = ref<HTMLElement | null>(null)
function closeOnOutsidePointer(event: PointerEvent) {
  if (!mobileMenuOpen.value) return
  if (headerShell.value?.contains(event.target as Node)) return
  mobileMenuOpen.value = false
}
onMounted(() => document.addEventListener('pointerdown', closeOnOutsidePointer))
onBeforeUnmount(() => document.removeEventListener('pointerdown', closeOnOutsidePointer))

/*
 * The pill adapts to what is under it, as iOS glass does: while the home
 * hero's sky is behind it, its content goes white over a deep navy frost; once
 * the hero has scrolled past, it is dark ink on light glass again. Over the
 * sky, dark 13px links measured 2.9 to 3.3:1, under the 4.5:1 small text needs.
 *
 * Anyone who asked for less transparency gets a solid white pill instead.
 */
const overSky = ref(false)
const solid = ref(false)
let frame = 0
function measureSky() {
  frame = 0
  // Any page whose hero is the painted sky marks it with data-sky-hero (the
  // home page and /download today), so the header needs no list of routes.
  const hero = document.querySelector('[data-sky-hero]')
  overSky.value = !solid.value && !!hero && hero.getBoundingClientRect().bottom > 76
}
function onScroll() { if (!frame) frame = requestAnimationFrame(measureSky) }
onMounted(() => {
  solid.value = window.matchMedia('(prefers-reduced-transparency: reduce)').matches
  measureSky()
  window.addEventListener('scroll', onScroll, { passive: true })
  window.addEventListener('resize', onScroll, { passive: true })
})
onBeforeUnmount(() => { window.removeEventListener('scroll', onScroll); window.removeEventListener('resize', onScroll); cancelAnimationFrame(frame) })
watch(() => route.path, () => nextTick(measureSky))
</script>

<template>
  <div class="landing" :class="{ 'immersive-home': route.path === '/' || route.path === '/download', 'immersive-demo': route.path === '/demo' }"
    @keydown.esc="mobileMenuOpen = false">
    <a class="skip-link" href="#main">Skip to content</a>
    <div ref="headerShell" class="header-shell" :class="{ 'over-sky': overSky, 'solid-header': solid }">
      <BaseLiquidGlass class="site-header" :radius="999" :displacement="22" :blur="0.7" :saturation="overSky ? 105 : 130" :aberration="0"
        :tint="overSky ? 'rgb(6 26 64 / 0.26)' : ''">
        <nav class="navigation" aria-label="Main navigation">
          <NuxtLink to="/" class="brand" aria-label="Meadow home"><img src="/meadow-logo.svg" alt="Meadow" width="154"
              height="36" /></NuxtLink>
          <div class="desktop-nav">
            <NuxtLink v-for="link in links" :key="link.to" :to="link.to" :target="link.external ? '_blank' : undefined"
              :rel="link.external ? 'noopener noreferrer' : undefined" class="nav-link">{{ link.label }}</NuxtLink>
          </div>
          <div class="desktop-actions">
            <a class="discord-icon" v-bind="DISCORD_LINK_ATTRS" title="Meadow on Discord"
              aria-label="Meadow on Discord">
              <BaseDiscordIcon :size="17" />
            </a>
            <AppStoreLink class="button button-primary">Get Meadow
              <ArrowRight :size="15" />
            </AppStoreLink>
          </div>
          <button class="mobile-toggle" :aria-label="mobileMenuOpen ? 'Close menu' : 'Open menu'"
            :title="mobileMenuOpen ? 'Close menu' : 'Open menu'" :aria-expanded="mobileMenuOpen"
            aria-controls="mobile-navigation" @click="mobileMenuOpen = !mobileMenuOpen">
            <X v-if="mobileMenuOpen" :size="24" />
            <Menu v-else :size="24" />
          </button>
        </nav>
      </BaseLiquidGlass>

      <!-- A sibling of the pill, not a child of it: the glass clips its own
           contents, and the drawer hangs below the pill. Same glass settings as
           the pill, but a much denser tint: this is a tall panel laid over body
           copy rather than a 52px bar, and at the pill's ~0.6 tint the page's
           own headings read straight through the menu labels. -->
      <Transition name="slingshot">
      <BaseLiquidGlass v-if="mobileMenuOpen" class="mobile-navigation" :radius="20" :displacement="41" :blur="0"
        :saturation="150" :aberration="0" over-light
        tint="linear-gradient(176deg, rgb(255 255 255 / 0.96), rgb(255 255 255 / 0.91) 46%, rgb(255 255 255 / 0.94))">
        <nav id="mobile-navigation" class="mobile-nav-body" aria-label="Mobile navigation">
          <NuxtLink v-for="(link, index) in links" :key="link.to" :to="link.to" :target="link.external ? '_blank' : undefined"
            :rel="link.external ? 'noopener noreferrer' : undefined" class="nav-link"
            :style="{ '--payload-index': index }">{{ link.label }}</NuxtLink>
          <div class="mobile-actions" :style="{ '--payload-index': links.length }">
            <a class="discord-icon" v-bind="DISCORD_LINK_ATTRS" title="Meadow on Discord"
              aria-label="Meadow on Discord">
              <BaseDiscordIcon :size="18" />
            </a>
            <AppStoreLink class="button button-primary">Get Meadow
              <ArrowRight :size="15" />
            </AppStoreLink>
          </div>
        </nav>
      </BaseLiquidGlass>
      </Transition>
    </div>
    <slot />
    <MeadowFooter />
    <BaseToast />
  </div>
</template>

<style>
/*
 * The app's own colours, by their names in Meadow/Design/DesignSystem.swift
 * and the Figma "Meadow Colors" variables, so the site and the app read as
 * one product.
 *
 * Green has two jobs, as in the app: `--accent` (accent/brand, #34C759) fills
 * buttons, and `--primary` (label/link, #1E8E4E) is green type. Meadow green
 * as text on paper is 2.2:1; the link green passes at body size. Type on a
 * green fill is `--on-accent` (label/on-brand), never white, for the same
 * reason the app made that switch.
 *
 * SF Pro first, as in the app. It is a local face on every Apple device, so
 * it never swaps in late; everyone else still gets the self-hosted Inter.
 */
:root {
  --primary: #1e8e4e;
  --primary-foreground: #06210f;
  --accent: #34c759;
  --accent-hover: #2fb552;
  --on-accent: #06210f;
  --background: #ffffff;
  --foreground: #0e130f;
  --muted-foreground: #5d655f;
  --border: #e0e2dd;
  --surface: #ffffff;
  font-family: -apple-system, BlinkMacSystemFont, 'Inter', 'Inter Fallback', sans-serif;
  color: var(--foreground);
  background: var(--background);
  font-synthesis: none;
  letter-spacing: 0;
}

* {
  box-sizing: border-box;
}

body {
  margin: 0;
}

/*
 * Nothing on this site scrolls sideways.
 *
 * Several sections deliberately break out of the content column: the album
 * carousel is `100vw` wide and the app tour paints a glow `-10vw` past each
 * edge. On desktop `100vw` also counts the scrollbar, so the page ends up a
 * scrollbar's width too wide; on a phone the glow does the same. Either way
 * the visitor can drag the whole layout off-centre into empty space.
 *
 * `clip` rather than `hidden` on purpose: `overflow: hidden` on the root turns
 * <html> into a scroll container, which silently kills `position: sticky` and
 * smooth anchor scrolling. `clip` simply refuses the overflow.
 */
html,
body {
  overflow-x: clip;
  max-width: 100%;
}

/* The hero's down arrow is an in-page anchor, and a jump cut from a full-bleed
   hero to the next section reads as a page change rather than a scroll. The
   offset keeps the target clear of the floating header. Anyone who has asked
   for less motion gets the jump back. */
html {
  scroll-behavior: smooth;
}

@media (prefers-reduced-motion: reduce) {
  html {
    scroll-behavior: auto;
  }
}

:target {
  scroll-margin-top: 88px;
}

button,
input,
a {
  -webkit-tap-highlight-color: transparent;
}

button,
input {
  font: inherit;
}

button,
a {
  touch-action: manipulation;
}

button {
  cursor: pointer;
  color: inherit;
}

a {
  color: inherit;
  text-decoration: none;
}

button:focus-visible,
a:focus-visible,
input:focus-visible {
  outline: 3px solid #6aace2;
  outline-offset: 5px;
}

.landing {
  min-height: 100svh;
  /* A second line of defence, scoped to the app shell: a child that bleeds
     past the edge is clipped here even if the document root is overridden. */
  overflow-x: clip;
  display: flex;
  flex-direction: column;
  background: var(--background);
}

/* The floating pill is the header, on every page. It was only ever applied on
   the home page, which left every other route with a plain bordered bar — the
   same site wearing two different hats. Sticky rather than fixed here: the
   header sits in the flow so page content starts below it, then detaches and
   floats as you scroll. The home page keeps `fixed`, because there it overlays
   a full-bleed hero.

   The shell owns position and width; the pill itself is Liquid Glass, and the
   mobile drawer hangs off the shell rather than out of the pane, which clips. */
.header-shell {
  position: sticky;
  top: 12px;
  z-index: 100;
  width: calc(100% - 48px);
  max-width: 1104px;
  margin: 12px auto 0;
  flex: 0 0 auto;
}

.site-header {
  border-radius: 999px;
}

/*
 * No text shadow on the header pill.
 *
 * The glass package hard-codes `text-shadow: 0 2px 12px rgba(0,0,0,0.4)` as an
 * inline style on the element it wraps the slot in, on the assumption that
 * glass floats over something dark. This pill does not: it is 40% white over a
 * near-white page, and the shadow smeared a grey halo under 13px nav labels.
 *
 * The package's own way out is `over-light`, but that prop does much more than
 * drop the shadow. It also lays two black fills over the pane (one of them at
 * full opacity in `mix-blend-overlay`) and halves the displacement, so the pill
 * would come out visibly darker and flatter. Overriding the one declaration is
 * the smaller change.
 *
 * Everything in the pill, rather than the one element the package puts it on.
 * An earlier version matched that element by its position in the package's own
 * DOM, which is a structure this repo does not control and cannot test against;
 * nothing in a header wants a text shadow, so the blunt rule is both safer and
 * a truer statement of the intent.
 *
 * `!important` is not a preference here. An inline style cannot be outranked
 * any other way. And no `:deep()`: this style block is global, so there is no
 * scope to reach through, and `:deep()` would be written out verbatim into an
 * invalid selector that the browser drops along with the declaration inside it.
 */
.site-header,
.site-header * {
  text-shadow: none !important;
}

.navigation {
  min-height: 52px;
  padding-inline: 22px;
}

.mobile-navigation {
  border-radius: 20px;
  top: calc(100% + 10px);
}

.immersive-home .header-shell {
  position: fixed;
  top: 12px;
  left: 24px;
  right: 24px;
  width: auto;
  margin: 0 auto;
}

.site-header .brand img {
  width: 120px;
}

.navigation {
  width: 100%;
}

.site-header .button {
  min-height: 34px;
  padding: 7px 17px;
  font-size: 12px;
}

/*
 * No home-page exception for the nav ink.
 *
 * This used to force white over the hero, from when the pill was a dense white
 * pane on a darker wash. With today's 40%-white glass the photo comes through
 * lightened — the sky under the links composites to around rgb(124,191,244),
 * where white text measures 1.6–2.0:1 and the standard dark ink measures
 * 7.3–13.5:1. So the hero gets the same ink as every other page.
 */

/* On a phone the demo runs edge to edge with no bezel, so the header floats
   over the map the way it does over the hero — in the flow it left a band of
   page above the map and cost the demo that much height. */
@media (max-width: 760px) {
  .immersive-demo .header-shell {
    position: fixed;
    top: 10px;
    left: 12px;
    right: 12px;
    width: auto;
    margin: 0;
  }
}

@media (max-width: 767px) {
  .header-shell {
    top: 10px;
    width: calc(100% - 24px);
  }

  .immersive-home .header-shell {
    left: 12px;
    right: 12px;
    width: auto;
  }

  .navigation {
    min-height: 50px;
    padding-inline: 18px;
  }
}

.navigation {
  max-width: 1248px;
  min-height: 58px;
  margin: 0 auto;
  padding: 0 28px;
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 24px;
}

.brand {
  display: inline-flex;
  align-items: center;
  flex-shrink: 0;
}

.brand img {
  display: block;
  width: 154px;
  height: auto;
  filter: brightness(0);
  opacity: .86;
}

.desktop-nav {
  display: flex;
  align-items: center;
  gap: 28px;
}

.nav-link {
  padding: 12px 0;
  height: 100%;
  font-size: 13px;
  font-weight: 500;
  transition: color 150ms;
}

.nav-link:hover{
  color: var(--primary);
}

.nav-link.router-link-exact-active {
  background: var(--primary);
  padding: 10px 15px;
  border-radius: 100px;
  color: white;
  font-weight: 600;
  height: 100%;
}

/* The glass package wraps the pill's content in an element with `text-white`,
   so anything that does not set its own colour inherits white and vanishes on
   the white pill. Set the normal ink here; the over-sky rules below win. */
.site-header .nav-link:not(.router-link-exact-active),
.site-header .mobile-toggle {
  color: var(--foreground);
}
.site-header .nav-link:not(.router-link-exact-active):hover {
  color: var(--primary);
}

/* Over the hero sky: white content on a deep frost (see overSky in the script). */
.header-shell .nav-link,
.header-shell .brand img,
.header-shell .discord-icon,
.header-shell .mobile-toggle {
  transition: color 200ms, filter 200ms, background 200ms, border-color 200ms;
}
.over-sky .site-header .nav-link:not(.router-link-exact-active) {
  color: #fff;
  text-shadow: 0 1px 10px rgb(0 18 56 / 0.35) !important;
}
.over-sky .site-header .nav-link:not(.router-link-exact-active):hover {
  color: #c9f7d6;
}
.over-sky .site-header .brand img {
  filter: brightness(0) invert(1);
  opacity: 1;
}
.over-sky .discord-icon {
  background: #ffffff24;
  border-color: #ffffff59;
  color: #fff;
}
.over-sky .mobile-toggle {
  color: #fff;
}

/* The drawer is a white sheet wherever the header sits, so its content keeps
   the normal ink even while the pill above it is in its over-sky white. */
.header-shell .mobile-navigation .nav-link:not(.router-link-exact-active) {
  color: var(--foreground);
  text-shadow: none !important;
}
.header-shell .mobile-navigation .nav-link:not(.router-link-exact-active):hover {
  color: var(--primary);
}
.header-shell .mobile-navigation .discord-icon {
  background: #fff;
  border-color: var(--border);
  color: var(--foreground);
}

/* Reduce Transparency: a plain white pill, no glass. */
.solid-header .navigation {
  background: #fff;
  border-radius: 999px;
  box-shadow: 0 0 0 1px var(--border), 0 6px 20px #0e130f14;
}

.desktop-actions,
.mobile-actions {
  display: flex;
  align-items: center;
  gap: 10px;
}

/* Sized to the CTA beside it rather than to the glyph, so the two read as one
   pair of controls rather than a button with something stuck to it. */
.discord-icon {
  display: grid;
  place-items: center;
  width: 34px;
  height: 34px;
  flex: 0 0 auto;
  border-radius: 50%;
  border: 1px solid var(--border);
  background: #fff;
  color: #5a6b5e;
  transition: color 150ms, border-color 150ms, background 150ms;
}

.discord-icon:hover {
  color: var(--primary);
  border-color: #1e8e4e55;
  background: #f3f9f1;
}

.immersive-home .discord-icon {
  border-color: #ffffff80;
  background: #ffffff5c;
  color: #36503d;
}

.immersive-home .discord-icon:hover {
  background: #ffffff9e;
  color: var(--primary);
}

.mobile-actions .discord-icon {
  width: 44px;
  height: 44px;
}

.button {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 10px;
  min-height: 40px;
  padding: 10px 21px;
  border: 1px solid transparent;
  border-radius: 999px;
  font-size: 13px;
  font-weight: 500;
  transition: background 150ms;
}

.button-ghost {
  background: transparent;
  border-color: #dfe3df;
}

.button-ghost:hover {
  background: #f1f5ef;
}

.button-primary {
  background: var(--accent);
  color: var(--on-accent);
  font-weight: 600;
}

.button-primary:hover {
  background: var(--accent-hover);
}

/*
 * The app's full-size actions (MeadowPrimaryButton, MeadowDarkButton): a
 * rounded rectangle with the 20pt continuous corner, not a capsule, 17pt
 * semibold, 52pt tall. Compact controls such as the header pill stay capsules,
 * the way iOS 26 draws them.
 */
.button-app {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 10px;
  min-height: 52px;
  padding: 0 26px;
  border-radius: 20px;
  border: 0;
  font-size: 17px;
  font-weight: 600;
  letter-spacing: -0.01em;
  transition: transform 160ms cubic-bezier(0.23, 1, 0.32, 1), background 150ms;
}

.button-app:active {
  transform: scale(0.97);
}

.button-app-light {
  background: #fff;
  color: #000;
}

.button-app-light:hover {
  background: #f2f2f2;
}

.button-app-dark {
  background: #000;
  color: #fff;
}

.button-app-dark:hover {
  background: #1c1c1e;
}

.button-app-green {
  background: var(--accent);
  color: var(--on-accent);
}

.button-app-green:hover {
  background: var(--accent-hover);
}

@media (prefers-reduced-motion: reduce) {
  .button-app:active {
    transform: none;
  }
}

.mobile-toggle {
  display: none;
  width: 44px;
  height: 44px;
  align-items: center;
  justify-content: center;
  background: transparent;
  border: 0;
}

.mobile-navigation {
  display: none;
}

.mobile-nav-body {
  display: flex;
  flex-direction: column;
  padding: 14px 20px 20px;
  overflow-y: auto;
}

/* Slingshot: the drawer is loaded against the pill, fired past its resting
   place, then pulled back into it. Closing winds up the same way — it dips a
   little further open before snapping back under the header. Transform origin
   is the top edge so the whole thing reads as hanging off the pill. */
.slingshot-enter-active {
  animation: slingshot-fire 520ms cubic-bezier(0.16, 1, 0.3, 1);
}

.slingshot-leave-active {
  animation: slingshot-recoil 300ms cubic-bezier(0.55, 0, 0.75, 0.2);
}

.slingshot-enter-active,
.slingshot-leave-active {
  transform-origin: top center;
  will-change: transform, opacity;
}

@keyframes slingshot-fire {
  0% {
    opacity: 0;
    transform: translateY(-14px) scaleY(0.34) scaleX(0.9);
  }

  45% {
    opacity: 1;
    transform: translateY(10px) scaleY(1.06) scaleX(1.01);
  }

  72% {
    transform: translateY(-4px) scaleY(0.98) scaleX(1);
  }

  100% {
    opacity: 1;
    transform: translateY(0) scaleY(1) scaleX(1);
  }
}

@keyframes slingshot-recoil {
  0% {
    opacity: 1;
    transform: translateY(0) scaleY(1) scaleX(1);
  }

  28% {
    opacity: 1;
    transform: translateY(8px) scaleY(1.04) scaleX(1.01);
  }

  100% {
    opacity: 0;
    transform: translateY(-14px) scaleY(0.3) scaleX(0.9);
  }
}

/* The stagger is the payload arriving after the launch, so it is cut along
   with the launch rather than left running on its own. */
.slingshot-enter-active .mobile-nav-body > * {
  animation: slingshot-payload 340ms cubic-bezier(0.16, 1, 0.3, 1) backwards;
  animation-delay: calc(90ms + var(--payload-index, 0) * 34ms);
}

@keyframes slingshot-payload {
  from {
    opacity: 0;
    transform: translateY(-10px);
  }

  to {
    opacity: 1;
    transform: translateY(0);
  }
}

@media (prefers-reduced-motion: reduce) {

  .slingshot-enter-active,
  .slingshot-leave-active,
  .slingshot-enter-active .mobile-nav-body > * {
    animation-duration: 1ms;
    animation-delay: 0ms;
  }
}

.site-footer {
  width: 100%;
  max-width: 1104px;
  padding: 55px 40px 26px;
  margin: auto auto 0;
  color: var(--muted-foreground);
  font-size: 11px;
}

.footer-top {
  display: grid;
  grid-template-columns: 2fr 1fr 1fr;
  gap: 32px;
  padding-bottom: 40px;
}

.footer-brand p {
  font-size: 12px;
  line-height: 1.8;
  margin: 18px 0 0;
}

.footer-top nav {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: 15px;
}

.footer-top nav>span {
  font-size: 10px;
  margin-bottom: 4px;
}

.footer-bottom {
  border-top: 1px solid var(--border);
  padding-top: 22px;
  display: flex;
  justify-content: space-between;
  gap: 24px;
}

.footer-bottom>div {
  display: flex;
  gap: 22px;
}

.site-footer a {
  display: inline-flex;
  align-items: center;
  gap: 7px;
  color: var(--foreground);
}

.skip-link {
  position: absolute;
  top: -100px;
  left: 16px;
  padding: 12px;
  z-index: 30;
  background: white;
}

.skip-link:focus {
  top: 10px;
}

.content-page {
  width: 100%;
  max-width: 1104px;
  margin: 0 auto;
  padding: 80px 40px 48px;
  flex: 1;
}

.page-intro {
  max-width: 720px;
  margin-bottom: 48px;
}

.eyebrow {
  color: var(--primary);
  font-size: 12px;
  font-weight: 700;
  margin: 0 0 18px;
}

.content-page h1 {
  margin: 0;
  font-size: 56px;
  font-weight: 500;
  line-height: 1.1;
  text-wrap: balance;
  color: var(--foreground);
}

.page-description {
  color: var(--muted-foreground);
  font-size: 18px;
  line-height: 1.8;
  max-width: 640px;
  margin: 24px 0 0;
}

h2 {
  margin: 0;
  font-size: 26px;
  line-height: 1.25;
  font-weight: 500;
}

.editorial-grid {
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: 32px;
  border-top: 1px solid var(--border);
  padding-top: 32px;
}

.editorial-grid article {
  min-width: 0;
}

.editorial-grid svg {
  color: var(--primary);
  margin-bottom: 24px;
}

.editorial-grid h2 {
  font-size: 22px;
}

.editorial-grid p,
.body-copy {
  color: var(--muted-foreground);
  font-size: 14px;
  line-height: 1.8;
}

.page-cta {
  margin-top: 36px;
}

.text-link {
  color: var(--primary);
  text-decoration: underline;
  text-underline-offset: 4px;
}

.form-note {
  font-size: 12px;
  line-height: 1.7;
  color: var(--muted-foreground);
}

.hero-video {
  width: 100%;
  max-width: 1024px;
  margin: 48px auto 0;
}

.hero-video video {
  display: block;
  width: 100%;
  height: auto;
  object-fit: contain;
}

@media (max-width: 1023px) {

  .desktop-nav,
  .desktop-actions {
    display: none;
  }

  .mobile-toggle {
    display: flex;
  }

  .navigation {
    min-height: 56px;
    padding: 0 24px;
  }

  /* The drawer is glass now. It sits outside the pill rather than inside it,
     so its own backdrop sampling is not nested in the header's — the earlier
     plain fill was there because a nested backdrop-filter is a no-op. */
  .mobile-navigation {
    display: flex;
    position: absolute;
    inset: calc(100% + 10px) 0 auto;
    max-height: calc(100svh - 96px);
  }

  .mobile-navigation .nav-link {
    display: flex;
    align-items: center;
    min-height: 44px;
    font-size: 14px;
  }

  /* The desktop active state is a filled pill, which in a full-width drawer
     stretches edge to edge and reads as a second CTA next to "Get Meadow",
     and its horizontal padding pushes the label out of line with the rest.
     In the drawer the current page is marked with ink instead. */
  .mobile-navigation .nav-link.router-link-exact-active {
    background: none;
    padding: 12px 0;
    border-radius: 0;
    color: var(--primary);
    font-weight: 600;
  }

  .mobile-actions {
    margin-top: 18px;
  }

  .mobile-actions .button {
    flex: 1;
    min-height: 44px;
  }
}

@media (max-width: 767px) {
  .navigation {
    padding: 0 20px;
    min-height: 56px;
  }

  .brand img {
    width: 139px;
  }

  .site-footer {
    padding: 40px 20px 24px;
    font-size: 10px;
  }

  .footer-top {
    grid-template-columns: 1fr 1fr;
    gap: 28px;
  }

  .footer-brand {
    grid-column: 1 / -1;
  }

  .footer-bottom {
    flex-direction: column;
    gap: 18px;
  }

  .content-page {
    padding: 56px 24px 32px;
  }

  .content-page h1 {
    font-size: 40px;
  }

  .page-description {
    font-size: 16px;
  }

  .editorial-grid {
    grid-template-columns: 1fr;
    gap: 24px;
  }

  .editorial-grid article+article {
    border-top: 1px solid var(--border);
    padding-top: 24px;
  }
}

@media (max-width: 359px) {
  .content-page h1 {
    font-size: 34px;
  }
}
</style>