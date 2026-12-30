<script setup lang="ts">
/**
 * The reading layout for the privacy policy and the terms. Each page
 * lists its sections and fills a slot named after each one, so no legal text
 * lives here and a heading can't drift from its link in the contents. On a wide screen the contents list is a walking route with the blue dot
 * beside the section being read. On a phone it is a bar along the bottom that
 * opens upwards, clear of the top bar.
 */
export interface LegalSection {
  id: string
  title: string
}

const props = defineProps<{ eyebrow: string; title: string; summary: string; updated: string; sections: LegalSection[] }>()

const first = computed(() => props.title.split(' ')[0])
const rest = computed(() => props.title.split(' ').slice(1).join(' '))

const active = ref(-1)
const prose = ref<HTMLElement>()
const toc = ref<HTMLElement>()
const jump = ref<HTMLDetailsElement>()
const dotY = ref(0)
const now = computed(() => props.sections[Math.max(0, active.value)])

let raf = 0
function follow() {
  raf = 0
  const all = prose.value?.querySelectorAll<HTMLElement>(':scope > section')
  if (!all?.length) return
  let at = 0
  all.forEach((el, i) => { if (el.getBoundingClientRect().top <= 140) at = i })
  // The last sections may be too short to ever reach the top.
  if (window.innerHeight + window.scrollY >= document.documentElement.scrollHeight - 2) at = all.length - 1
  active.value = at
  const item = toc.value?.querySelectorAll<HTMLElement>('li')[at]
  if (item) dotY.value = item.offsetTop + 17
}
const onScroll = () => { if (!raf) raf = requestAnimationFrame(follow) }

// Keep the current line in view when the list is taller than the window.
watch(active, (i) => {
  const box = toc.value
  const item = box?.querySelectorAll<HTMLElement>('li')[i]
  if (!box || !item || box.scrollHeight <= box.clientHeight) return
  box.scrollTop = item.offsetTop - box.clientHeight / 2
}, { flush: 'post' })

function shut(refocus = false) {
  if (!jump.value?.open) return
  jump.value.open = false
  if (refocus) jump.value.querySelector('summary')?.focus()
}
const onKey = (e: KeyboardEvent) => { if (e.key === 'Escape') shut(true) }
const onPress = (e: PointerEvent) => { if (!jump.value?.contains(e.target as Node)) shut() }

onMounted(() => {
  follow()
  window.addEventListener('scroll', onScroll, { passive: true })
  window.addEventListener('resize', onScroll)
  window.addEventListener('keydown', onKey)
  window.addEventListener('pointerdown', onPress)
})
onBeforeUnmount(() => {
  cancelAnimationFrame(raf)
  window.removeEventListener('scroll', onScroll)
  window.removeEventListener('resize', onScroll)
  window.removeEventListener('keydown', onKey)
  window.removeEventListener('pointerdown', onPress)
})
</script>

<template>
  <main id="main" class="legal">
    <header class="head">
      <div class="wrap">
        <h1 class="shout">{{ first }} <span>{{ rest }}</span></h1>
        <p class="summary">{{ summary }}</p>
        <p class="updated">Last updated {{ updated }}</p>
      </div>
    </header>

    <div class="wrap body">
      <nav ref="toc" class="toc" aria-label="Contents">
        <ol :class="{ walking: active >= 0 }" :style="{ '--y': `${dotY}px` }">
          <li v-for="(s, i) in sections" :key="s.id">
            <a :href="`#${s.id}`" :aria-current="i === active ? 'true' : undefined">{{ s.title }}</a>
          </li>
        </ol>
      </nav>

      <details ref="jump" class="jump">
        <summary>
          <span class="jump-label">Contents</span>
          <span class="jump-now">{{ now?.title }}</span>
        </summary>
        <nav aria-label="Contents">
          <ol>
            <li v-for="(s, i) in sections" :key="s.id">
              <a :href="`#${s.id}`" :aria-current="i === active ? 'true' : undefined" @click="shut()">{{ s.title }}</a>
            </li>
          </ol>
        </nav>
      </details>

      <div ref="prose" class="prose">
        <section v-for="(s, i) in sections" :id="s.id" :key="s.id" :aria-labelledby="`${s.id}-title`">
          <h2 :id="`${s.id}-title`"><span>{{ i + 1 }}</span> {{ s.title }}</h2>
          <slot :name="s.id" />
        </section>
      </div>
    </div>
  </main>
</template>

<style scoped>
.legal { --read: #087533; background: #fff; color: var(--ink); }
.head { padding: clamp(116px, 14svh, 144px) 0 clamp(40px, 4vw, 60px); background: linear-gradient(#4ddb80, #27b45a); color: var(--deep); }
.head .shout { font-size: var(--t-page); }
.head .shout span { display: block; color: #fff; }
.summary { max-width: 36em; margin: 18px 0 0; font-size: 18px; line-height: 1.5; font-weight: 500; text-wrap: pretty; }
.updated { margin: 18px 0 0; font-size: 16px; }

.body { display: grid; grid-template-columns: 270px minmax(0, 65ch); gap: clamp(48px, 8vw, 120px); align-items: start; padding: clamp(56px, 7vw, 96px) 0 clamp(80px, 10vw, 140px); font-size: 17px; }

/* The route down the side, and the walker. */
.toc { position: sticky; top: 92px; max-height: calc(100svh - 116px); overflow-y: auto; scrollbar-width: none; }
ol { list-style: none; margin: 0; padding: 0; }
.toc ol { position: relative; padding-left: 34px; }
.toc ol::before { content: ''; position: absolute; left: 11px; top: 16px; bottom: 16px; width: 6px; background: radial-gradient(circle, var(--walk) 2px, transparent 2.5px) 0 0 / 6px 11px; opacity: 0.45; }
.toc ol::after { content: ''; position: absolute; left: 5px; top: -9px; box-sizing: border-box; width: 18px; height: 18px; border: 3px solid #fff; border-radius: 50%; background: var(--walk); box-shadow: 0 0 0 4px rgb(0 122 255 / 0.18); transform: translateY(var(--y)); opacity: 0; transition: transform 420ms cubic-bezier(0.3, 1.2, 0.4, 1); }
.toc ol.walking::after { opacity: 1; }
.toc a { display: block; padding: 6px 4px; font-size: 15px; line-height: 22px; color: var(--soft); text-decoration: none; }
.toc a:hover { color: var(--deep); text-decoration: underline dotted 2px; text-underline-offset: 5px; }
.toc a[aria-current] { color: var(--deep); font-weight: 700; }

.jump { display: none; }

.prose { min-width: 0; line-height: 1.65; }
.prose section { scroll-margin-top: 100px; }
.prose section + section { margin-top: 68px; }
h2 { margin: 0 0 20px; font-family: "Archivo Variable", "Arial Black", sans-serif; font-weight: 800; font-size: clamp(1.5rem, 2.3vw, 1.95rem); line-height: 1.15; font-stretch: 112%; letter-spacing: -0.02em; color: var(--deep); text-wrap: balance; }
h2 span { margin-right: 0.3em; color: var(--read); }
.prose :deep(h3) { margin: 34px 0 10px; font-size: 19px; font-weight: 700; line-height: 1.3; letter-spacing: -0.01em; color: var(--deep); }
.prose :deep(p) { margin: 0 0 17px; text-wrap: pretty; }
.prose :deep(ul) { margin: 0 0 17px; padding: 0 0 0 1.25em; list-style: disc; }
.prose :deep(li) { margin: 0 0 9px; padding-left: 4px; }
.prose :deep(li)::marker { color: var(--read); }
.prose :deep(strong) { font-weight: 700; color: var(--deep); }
.prose :deep(a) { color: var(--read); font-weight: 600; text-decoration: underline dotted 2px; text-underline-offset: 5px; overflow-wrap: anywhere; }
.prose :deep(a:hover) { text-decoration-style: solid; }
.prose :deep(.callout) { margin: 0 0 22px; padding: 26px 28px; background: var(--mist); font-size: 18px; }
.prose :deep(.callout p:last-child) { margin-bottom: 0; }
.legal :deep(a:focus-visible), summary:focus-visible { outline: 3px solid var(--deep); outline-offset: 3px; }
.toc a:focus-visible { outline-offset: -3px; }

@media (max-width: 860px) {
  .body { display: flex; flex-direction: column; align-items: stretch; gap: 0; padding-bottom: 0; }
  .toc { display: none; }
  .prose { padding-bottom: 72px; }
  .prose section { scroll-margin-top: 88px; }
  .prose :deep(.callout) { margin-inline: -24px; padding: 24px; }
  /* First in the reading order, last on the screen. */
  .jump { display: block; order: 1; position: sticky; bottom: 0; z-index: 10; margin-inline: -24px; background: var(--deep); color: #fff; }
  summary { display: flex; align-items: center; gap: 12px; min-height: 54px; padding: 0 24px env(safe-area-inset-bottom); cursor: pointer; list-style: none; font-size: 16px; }
  summary::-webkit-details-marker { display: none; }
  summary::after { content: ''; flex: none; width: 9px; height: 9px; margin: 5px 4px 0 auto; border: solid currentColor; border-width: 3px 0 0 3px; transform: rotate(45deg); }
  .jump[open] summary::after { margin-top: -5px; transform: rotate(225deg); }
  .jump-label { font-weight: 700; color: var(--mint); }
  .jump-now { min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  summary:focus-visible, .jump a:focus-visible { outline-color: var(--gold); outline-offset: -4px; }
  .jump nav { position: absolute; left: 0; right: 0; bottom: 100%; max-height: 62svh; overflow-y: auto; overscroll-behavior: contain; padding: 18px 0 10px; background: var(--deep); }
  .jump a { display: block; padding: 11px 24px; font-size: 17px; line-height: 1.35; color: #fff; text-decoration: none; }
  .jump a[aria-current] { color: var(--mint); font-weight: 700; }
}
@media (prefers-reduced-motion: reduce) { .toc ol::after { transition: none; } }

@media print {
  .toc, .jump { display: none; }
  .head { padding: 0 0 20pt; background: none; }
  .head .shout { font-size: 30pt; }
  .head .shout span { display: inline; color: inherit; }
  .body { display: block; padding: 0; font-size: 11pt; }
  .prose section + section { margin-top: 22pt; }
  h2, .prose :deep(h3) { break-after: avoid; }
  .prose :deep(.callout) { margin-inline: 0; padding: 0; background: none; font-size: inherit; }
}
</style>

<!-- Paper has no use for the site around the document. -->
<style>
@media print { .site:has(> .legal) > :is(.skip, .top, .foot) { display: none; } }
</style>
