<script setup lang="ts">
import { ArrowRight, MapPin, Sprout, Headphones } from '@lucide/vue'
useSeoMeta({ title: 'The product — Meadow', description: 'Plant a track in a real place. Walk nearby to discover what someone left for you.' })
</script>

<template>
  <main id="main" class="content-page">
    <header class="page-intro"><p class="eyebrow">Meet Meadow</p><h1>A song. A place. A connection.</h1><p class="page-description">Music means more when it comes with a story. Meadow is a native iOS app for leaving songs in real places and finding the ones other people leave behind.</p></header>
    <section class="editorial-grid" aria-label="How Meadow works">
      <article><Sprout :size="28" /><h2>Leave a song</h2><p>Choose a track, plant it where you are, and add a note. A favorite corner becomes a small discovery waiting for someone else.</p></article>
      <article><MapPin :size="28" /><h2>Walk a little closer</h2><p>Seeds appear when you are within 200 metres. No browsing distant streets from your sofa. The place is part of the experience.</p></article>
      <article><Headphones :size="28" /><h2>Take the feeling with you</h2><p>Listen to a 30-second preview and collect the seed in your garden. Collecting is free, forever.</p></article>
    </section>
    <NuxtLink to="/features" class="button button-primary page-cta">Explore the features <ArrowRight :size="16" /></NuxtLink>
    <MeadowFilm />
  </main>
</template>