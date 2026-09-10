<script setup lang="ts">
import { Coffee, Sunrise, TrainFront, ArrowRight } from '@lucide/vue'
useSeoMeta({ title: 'A few ways to wander — Meadow', description: 'Imagine the songs you might leave on a morning walk, at a favorite cafe, or along your daily commute.' })
</script>

<template>
  <main id="main" class="content-page">
    <header class="page-intro"><p class="eyebrow">A few possibilities</p><h1>Every place has a soundtrack.</h1><p class="page-description">A few ways a song could turn an ordinary moment into something worth keeping.</p></header>
    <section class="editorial-grid" aria-label="Example experiences">
      <article><Coffee :size="28" /><h2>Your favorite corner</h2><p>Leave a mellow track outside your regular cafe. Add a note about slow mornings. Someone on their way to work might find exactly what they needed.</p></article>
      <article><Sunrise :size="28" /><h2>The long way home</h2><p>Take a walk through the park and discover a seed nearby. Stop for a preview. Collect a song you might never have searched for.</p></article>
      <article><TrainFront :size="28" /><h2>A familiar route</h2><p>Plant the song that has been keeping you company on your commute. Give another person’s everyday journey a new soundtrack.</p></article>
    </section>
    <NuxtLink to="/signup" class="button button-primary page-cta">Find your next favorite <ArrowRight :size="16" /></NuxtLink>
    <MeadowFilm />
  </main>
</template>