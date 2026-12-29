<script setup lang="ts">
import { Coffee, Sunrise, TrainFront, ArrowRight } from '@lucide/vue'
useMeadowSeo({ title: 'A few ways to wander — Meadow', description: 'Three examples of planting a song in Meadow: outside a cafe, along a park walk, and on a commute, and how the next person finds it.' })
</script>

<template>
  <main id="main" class="content-page">
    <header class="page-intro"><p class="eyebrow">A few possibilities</p><h1 class="shout">Where people plant songs</h1><p class="page-description">Three places a seed could go, and what happens when someone walks past it.</p></header>
    <section class="editorial-grid" aria-label="Example experiences">
      <article><Coffee :size="28" /><h2>Your favorite corner</h2><p>Leave a mellow track outside your regular cafe. Add a note about slow mornings. Someone on their way to work might find exactly what they needed.</p></article>
      <article><Sunrise :size="28" /><h2>The long way home</h2><p>Take a walk through the park and discover a seed nearby. Stop for a preview. Collect a song you might never have searched for.</p></article>
      <article><TrainFront :size="28" /><h2>A familiar route</h2><p>Plant the song that has been keeping you company on your commute. Someone who walks the same way to the station can collect it.</p></article>
    </section>
    <AppStoreLink class="button button-primary page-cta">Get Meadow <ArrowRight :size="16" /></AppStoreLink>
    <MeadowFilm />
  </main>
</template>