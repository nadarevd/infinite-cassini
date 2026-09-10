<script setup lang="ts">
import { Check, ArrowRight } from '@lucide/vue'
useSeoMeta({ title: 'Pricing — Meadow', description: 'Collecting is free forever. Meadow+ is $3.99 per month or $24.99 per year, for the people who leave the songs.' })
</script>

<template>
  <main id="main" class="content-page">
    <header class="page-intro"><p class="eyebrow">Meadow & Meadow+</p><h1>Collecting is free. Forever.</h1><p class="page-description">Meadow+ is for the people who leave the songs. A little more room to plant, grow, and make a place your own.</p></header>
    <section class="plans" aria-label="Compare plans">
      <article><p class="eyebrow">Meadow</p><h2>For every explorer</h2><p class="price">$0</p><p class="body-copy">All the joy of finding something unexpected.</p><ul><li><Check :size="17" />Unlimited collecting</li><li><Check :size="17" />Nearby discovery and 30-second previews</li><li><Check :size="17" />A weekly planting allowance</li><li><Check :size="17" />Seeds live for 7 days</li><li><Check :size="17" />Your garden and community feed</li></ul><NuxtLink to="/signup" class="button button-ghost">Get launch updates <ArrowRight :size="16" /></NuxtLink></article>
      <article><p class="eyebrow">Meadow+</p><h2>Leave a little more</h2><p class="price">$3.99 <span>/ month</span></p><p class="body-copy">Or $24.99 per year. $0.99 for your first month on the monthly plan.*</p><ul><li><Check :size="17" />Unlimited planting</li><li><Check :size="17" />Seeds live for 30 days</li><li><Check :size="17" />Apple Music playlist export</li><li><Check :size="17" />Month, 6-month, and year stats</li><li><Check :size="17" />Gold, Neon, and Vinyl markers</li></ul><NuxtLink to="/signup" class="button button-primary">Get launch updates <ArrowRight :size="16" /></NuxtLink></article>
    </section>
    <p class="form-note pricing-note">*Introductory offer for eligible new subscribers on the monthly plan; one offer per subscription group per Apple Account. Playlist export requires an Apple Music subscription. Subscriptions are managed in the iOS app through Apple.</p>
  </main>
</template>

<style scoped>
.plans { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); border-block: 1px solid var(--border); }
.plans article { padding: 36px 40px 36px 0; }
.plans article + article { padding-left: 40px; border-left: 1px solid var(--border); }
.price { font-size: 44px; font-weight: 500; margin: 24px 0 12px; }
.price span { font-size: 14px; color: var(--muted-foreground); }
ul { list-style: none; padding: 0; margin: 28px 0; }
li { display: flex; align-items: flex-start; gap: 10px; font-size: 14px; line-height: 1.6; margin: 15px 0; }
li svg { flex-shrink: 0; color: var(--primary); margin-top: 3px; }
.pricing-note { max-width: 760px; margin-top: 24px; }
@media (max-width: 767px) { .plans { grid-template-columns: 1fr; } .plans article { padding: 32px 0; } .plans article + article { padding-left: 0; border-left: 0; border-top: 1px solid var(--border); } }
</style>