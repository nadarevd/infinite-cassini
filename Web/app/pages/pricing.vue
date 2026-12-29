<script setup lang="ts">
/**
 * Pricing, in the green design: a heap of songs because collecting is free,
 * what Meadow+ adds, the two prices, then the questions.
 *
 * The website sells nothing: Meadow+ is bought in the app, from Apple.
 * Every line must match docs/marketing/facts.md and Meadow/docs/PRICING.md.
 */
import CoverPile from '~/components/site/CoverPile.vue'
import PlainAnswers from '~/components/site/PlainAnswers.vue'
import SideBySide from '~/components/site/SideBySide.vue'

useMeadowSeo({
  title: 'Pricing — Meadow',
  description: 'Meadow is free to use. Meadow+ is $4.99 a month, or $35.99 a year with a one-week free trial. Collecting songs is free and unlimited.',
})

const questions = [
  { question: 'What does Meadow cost?',
    answer: 'Meadow is free to download and use. Meadow+ is an optional auto-renewing subscription, sold by Apple inside the app.' },
  { question: 'I joined during the beta. Do I keep Meadow+?',
    answer: 'Founding members keep Meadow+ for as long as Meadow offers it, at no charge, on the account that has it. Founding membership is closed to new accounts. You can see yours in the app under Settings, Membership.' },
  { question: 'What else comes with Meadow+?',
    answer: 'Besides more planting, 30-day seeds, background auto-plant and stats for every year, you get Apple Music playlist export for your garden, Meadow+ marker skins, and a + badge beside your name, which you can hide.' },
  { question: 'How long do seeds last?',
    answer: 'Seeds planted with Meadow+ last 30 days and seeds planted with a free account last 5 days. Songs you collect stay in your garden either way.' },
  { question: 'Is collecting free?',
    answer: 'Yes. Collecting, your garden, search, quests and the feed are free, with no limit and no garden cap.' },
  { question: 'Do I need an Apple Music subscription?',
    answer: 'No. Meadow plays 30-second previews from Apple’s catalogue, which needs no subscription.' },
  { question: 'What does Meadow+ cost?',
    answer: 'Meadow+ is $4.99 a month, or $35.99 a year with a one-week free trial. The yearly plan saves 40%. It is sold by Apple in the app and renews automatically until you cancel, which you can do in your Apple Account settings.' },
]
</script>

<template>
    <main id="main">
      <section class="free">
        <h1 class="shout">Every song you find <span class="mid">is free</span></h1>
        <p class="free-line">Collect as many as you like. Want to plant more of your own? <a href="#prices">Meadow+ is $4.99 a month or $35.99 a year.</a></p>
        <CoverPile />
      </section>

      <section class="both">
        <div class="wrap">
          <h2 id="both-title" class="shout">The whole list, <span class="green">side by side</span></h2>
          <SideBySide />
        </div>
      </section>

      <section id="prices" class="prices">
        <div class="wrap">
          <div class="prices-top">
            <h2 class="shout">Plant as much <span class="mint">as you like</span></h2>
            <img src="/images/app/badges/meadow-plus.png" alt="Meadow+" width="240" height="240" loading="lazy">
          </div>
          <ul class="tags">
            <li>
              <p class="shout price">$35.99 <span>a year</span></p>
              <p class="note">Your first week is free. Works out to $3.00/mo.</p>
              <span class="hand save">Save 40%</span>
            </li>
            <li>
              <p class="shout price">$4.99 <span>a month</span></p>
              <p class="note">Billed monthly.</p>
            </li>
          </ul>
          <div class="sold">
            <AppStoreBadge :height="52" />
            <div>
              <p>Meadow is free to download. Meadow+ is sold by Apple in the app and renews automatically until you cancel in your Apple Account settings. Prices are in US dollars and may differ by country.</p>
              <p>Founding members from the beta keep Meadow+ for as long as Meadow offers it.</p>
              <p><NuxtLink to="/terms">Terms of Use</NuxtLink> <NuxtLink to="/privacy">Privacy Policy</NuxtLink></p>
            </div>
          </div>
        </div>
      </section>

      <section class="ask">
        <div class="wrap ask-grid">
          <div class="ask-head">
            <h2 class="shout">Good <span class="green">questions</span></h2>
            <p>Still curious? Try Meadow in your browser.</p>
            <NuxtLink to="/demo">Try the demo</NuxtLink>
          </div>
          <PlainAnswers :items="questions" />
        </div>
      </section>
    </main>
</template>

<style scoped>
.free { overflow: clip; padding-top: clamp(108px, 14svh, 140px); background: var(--dawn); color: var(--deep); text-align: center; }
.free .shout { width: min(1000px, 100% - 48px); margin-inline: auto; font-size: var(--t-page); }
.mid { color: #fff; }
.free-line { max-width: 34em; margin: 18px auto 0; padding-inline: 24px; font-size: 18px; line-height: 1.5; font-weight: 500; text-wrap: balance; }
.free-line a { color: inherit; font-weight: 600; text-decoration: underline; text-underline-offset: 4px; }

.both { background: #fff; padding: clamp(64px, 7vw, 104px) 0; }
.both h2 { text-align: center; font-size: var(--t-section); color: var(--deep); }

.prices { background: linear-gradient(#0c8a3c, #087533 40%, #054d21); color: #fff; padding: clamp(60px, 6vw, 92px) 0; }
.prices .wrap { max-width: 860px; }
.prices-top { display: flex; align-items: center; justify-content: space-between; gap: 24px; }
.prices-top h2 { font-size: var(--t-section); }
.prices-top img { flex: none; width: clamp(72px, 7vw, 100px); height: auto; transform: rotate(9deg); transition: transform 900ms cubic-bezier(0.3, 1.4, 0.5, 1); }
@media (hover: hover) { .prices-top img:hover { transform: rotate(189deg); } }
.tags { list-style: none; display: grid; grid-template-columns: 1.35fr 1fr; margin: clamp(28px, 3vw, 44px) 0; padding: 0; }
.tags li { position: relative; }
.tags li + li { padding-left: clamp(24px, 4vw, 52px); border-left: 1px solid rgb(255 255 255 / 0.28); }
.price { font-size: clamp(1.9rem, 3.1vw, 2.75rem); white-space: nowrap; }
.price span { font: 500 17px/1 -apple-system, "SF Pro Text", Inter, sans-serif; letter-spacing: 0; text-transform: none; }
.note { margin: 10px 0 0; font-size: 16px; line-height: 1.45; color: rgb(255 255 255 / 0.9); }
.save { position: absolute; left: clamp(250px, 24vw, 292px); top: -6px; font-size: 32px; color: var(--gold); transform: rotate(-6deg); white-space: nowrap; }
.sold { display: grid; grid-template-columns: auto minmax(0, 33em); align-items: start; gap: 24px 48px; }
.sold p { margin: 0 0 10px; font-size: 15px; line-height: 1.55; color: rgb(255 255 255 / 0.9); text-wrap: pretty; }
.sold p:last-child { margin: 0; display: flex; gap: 24px; }
.sold a:not(.app-store-badge) { padding: 4px 0; color: #fff; font-weight: 600; text-decoration: underline; text-underline-offset: 4px; }
.prices a:focus-visible, .free-line a:focus-visible { outline: 3px solid currentColor; outline-offset: 4px; border-radius: 4px; }

.ask { background: linear-gradient(#f1fbf4, #fff); padding: clamp(64px, 7vw, 104px) 0; }
.ask-grid { display: grid; grid-template-columns: minmax(0, 0.7fr) minmax(0, 1fr); gap: 32px clamp(32px, 6vw, 96px); align-items: start; }
.ask h2 { font-size: var(--t-section); color: var(--deep); }
.ask-head p { margin: 18px 0 6px; font-size: 17px; line-height: 1.45; }
.ask-head a { display: inline-block; padding: 6px 0 5px; border-bottom: 2px dotted var(--leaf); color: var(--deep); font-size: 17px; font-weight: 600; text-decoration: none; }
.ask-head a:hover { border-bottom-color: var(--deep); }
.ask-head a:focus-visible { outline: 3px solid var(--leaf); outline-offset: 4px; border-radius: 4px; }

@media (max-width: 860px) {
  .ask-grid, .sold { grid-template-columns: minmax(0, 1fr); }
}
@media (max-width: 620px) {
  .tags { grid-template-columns: minmax(0, 1fr); gap: 24px; }
  .tags li + li { padding: 24px 0 0; border-left: 0; border-top: 1px solid rgb(255 255 255 / 0.28); }
  .save { left: 226px; font-size: 28px; }
}
@media (prefers-reduced-motion: reduce) { .prices-top img { transition: none; } .prices-top img:hover { transform: rotate(9deg); } }
</style>
