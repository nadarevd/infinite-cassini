<script setup lang="ts">
/**
 * Help, in the new design. Whoever lands here wants a person or an answer, so
 * the address comes first and all four answers are already open.
 */
import WriteToUs from '~/components/site/WriteToUs.vue'

useMeadowSeo({ title: 'Resources & support — Meadow', description: 'Get in touch with Meadow, read our privacy policy, and find answers to common questions.' })

const questions = [
  { question: 'Do I need Apple Music?', answer: 'No. Meadow plays 30-second previews from Apple’s free catalogue, which needs no subscription. To hear the whole song, open it in Apple Music from the seed.' },
  { question: 'Can I listen to full songs?', answer: 'Meadow plays 30-second previews, not full recordings. It does not host or sell music.' },
  { question: 'Can I explore seeds in another city?', answer: 'Seeds appear on your map as mysteries once you are within 500 metres, and reveal their song within 50 metres. Further away, rustling grass shows where seeds are and the compass points to the nearest one, in any city.' },
  { question: 'Where can I get Meadow?', answer: 'Meadow is free on the App Store, for iPhone with iOS 26.2 or later. Tap Get Meadow anywhere on this site, or search for Meadow in the App Store.' },
]
// Built from the same list the page shows, so search engines read what visitors do.
useHead({ script: [{ key: 'faq-ld', type: 'application/ld+json', innerHTML: JSON.stringify({ '@context': 'https://schema.org', ...faqPageSchema(questions, `${SITE_URL}/resources`) }) }] })
</script>

<template>
    <main id="main">
      <section class="hello">
        <div class="wrap">
          <h1 class="shout">Stuck? <span>Say hello</span></h1>
          <p class="lead">Questions, bug reports, feedback. Send it to the Meadow team, or <a href="#good-to-know">look for your answer below</a>.</p>
          <WriteToUs />
        </div>
      </section>

      <section id="good-to-know" class="know" aria-labelledby="know-title">
        <div class="wrap">
          <h2 id="know-title" class="shout">Good <span class="green">to know</span></h2>
          <div v-for="q in questions" :key="q.question" class="qa">
            <h3>{{ q.question }}</h3>
            <p>{{ q.answer }}</p>
          </div>
        </div>
      </section>

      <section class="hang" aria-labelledby="hang-title">
        <div class="wrap hang-row">
          <div>
            <h2 id="hang-title" class="shout">Or ask <span class="green">everyone</span></h2>
            <p>Other people who plant songs are on our Discord.</p>
            <a class="join" v-bind="DISCORD_LINK_ATTRS">Join the Discord<span class="sr"> (opens in a new tab)</span></a>
          </div>
          <div class="crowd" aria-hidden="true">
            <img v-for="s in ['cherry', 'glossy', 'eldertree', 'vinyl', 'matte']" :key="s" :src="`/images/app/markers/marker-${s}-lg.webp`" alt="" loading="lazy">
          </div>
        </div>
      </section>

      <section class="print" aria-label="Privacy and terms">
        <div class="wrap docs">
          <div class="doc">
            <h2 class="shout"><NuxtLink to="/privacy">Privacy Policy</NuxtLink></h2>
            <p>Read how Meadow handles your information and location.</p>
          </div>
          <div class="doc">
            <h2 class="shout"><NuxtLink to="/terms">Terms of Use</NuxtLink></h2>
            <p>Our published terms cover your use of Meadow.</p>
          </div>
        </div>
      </section>
    </main>
</template>

<style scoped>
.hello { padding: clamp(116px, 14svh, 144px) 0 clamp(40px, 4vw, 60px); background: linear-gradient(#4ddb80, #27b45a); color: var(--deep); }
.hello .shout { font-size: var(--t-page); }
.hello .shout span { color: #fff; }
.lead { max-width: 34em; margin: 18px 0 clamp(32px, 3.4vw, 48px); font-size: 18px; font-weight: 500; line-height: 1.5; text-wrap: pretty; }
.lead a { color: inherit; text-decoration: underline dotted 1.5px; text-underline-offset: 5px; }
.lead a:hover { text-decoration-style: solid; }

.know { padding: clamp(64px, 7vw, 104px) 0 clamp(48px, 5vw, 72px); background: #fff; }
.know .shout { margin-bottom: clamp(28px, 3vw, 44px); font-size: var(--t-section); color: var(--deep); }
.qa { display: grid; grid-template-columns: minmax(0, 0.8fr) minmax(0, 1fr); gap: 8px clamp(32px, 6vw, 88px); }
.qa + .qa { margin-top: clamp(28px, 2.8vw, 40px); }
.qa h3 { margin: 0; font-size: var(--t-item); font-weight: 600; line-height: 1.35; letter-spacing: -0.01em; color: var(--deep); text-wrap: balance; }
.qa p { max-width: 36em; margin: 0; font-size: 17px; line-height: 1.6; color: var(--soft); text-wrap: pretty; }

.hang { padding: 0 0 clamp(64px, 7vw, 104px); background: #fff; }
.hang-row { display: grid; grid-template-columns: minmax(0, 0.8fr) minmax(0, 1fr); gap: 32px clamp(32px, 6vw, 88px); align-items: end; }
.hang .shout { font-size: var(--t-section); color: var(--deep); }
.hang p { margin: 14px 0 10px; font-size: 17px; line-height: 1.5; color: var(--soft); }
.join { display: inline-block; padding: 6px 0 5px; border-bottom: 2px dotted var(--leaf); color: var(--deep); font-size: 17px; font-weight: 600; text-decoration: none; }
.join:hover { border-bottom-color: var(--deep); }
/* Seeds along the walking route. */
.crowd { display: flex; align-items: flex-end; justify-content: space-between; padding: 0 12px 12px;
  background: radial-gradient(circle, var(--walk) 2px, transparent 2.5px) 0 100% / 13px 6px repeat-x; }
.crowd img { display: block; width: auto; height: clamp(66px, 7.4vw, 104px); transform-origin: 50% 100%; transition: transform 420ms cubic-bezier(0.3, 1.7, 0.5, 1); }
@media (hover: hover) { .crowd img:hover { transform: rotate(-5deg) scale(1.06); } }
.sr { position: absolute; width: 1px; height: 1px; overflow: hidden; clip-path: inset(50%); }

.print { padding: clamp(56px, 6vw, 88px) 0; background: linear-gradient(#087533, #054d21 45%, #000); color: #fff; }
.docs { display: grid; grid-template-columns: 1fr 1fr; gap: 40px clamp(32px, 6vw, 88px); }
.doc .shout { font-size: clamp(1.4rem, 2.3vw, 2rem); }
.doc a { color: var(--mint); text-decoration: none; }
/* The walking route again, under the words. */
.doc a::after { content: ''; display: block; height: 6px; margin-top: 12px; background: radial-gradient(circle, currentColor 1.6px, transparent 2px) 0 0 / 10px 6px repeat-x; opacity: 0.5; transition: opacity 240ms; }
.doc a:hover { color: #fff; }
.doc a:hover::after { opacity: 1; }
.doc p { margin: 12px 0 0; font-size: 16px; line-height: 1.5; }

.lead a:focus-visible, .join:focus-visible { outline: 3px solid var(--deep); outline-offset: 4px; }
.doc a:focus-visible { outline: 3px solid var(--gold); outline-offset: 6px; }
@media (max-width: 860px) { .qa, .hang-row, .docs { grid-template-columns: minmax(0, 1fr); } }
@media (prefers-reduced-motion: reduce) { .crowd img { transition: none; } }
</style>
