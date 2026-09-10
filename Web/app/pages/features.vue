<script setup lang="ts">
import { MapPin, Sprout, Flower2, MessageCircle, Music2, TreeDeciduous, ArrowRight } from '@lucide/vue'
useSeoMeta({ title: 'Features — Meadow', description: 'Discover nearby seeds, plant songs, grow a garden, and connect over music.' })
const features = [
  { id: 'discover', icon: MapPin, title: 'Discover nearby', body: 'Your map reveals seeds within 200 metres. Get close to hear a 30-second preview and find a song chosen by someone who was there before you.' },
  { id: 'plant', icon: Sprout, title: 'Plant a song', body: 'Search the catalogue, choose your track, and leave it at your current location. Add a note to tell the story behind the song.' },
  { id: 'garden', icon: Flower2, title: 'Keep a garden', body: 'The seeds you collect become your own collection. A record of the songs, places, and unexpected moments you found along the way.' },
  { id: 'growth', icon: TreeDeciduous, title: 'Watch it grow', body: 'Seeds grow from sprout to bloom to tree as they age and people pick them up. Your small contribution becomes part of the neighbourhood.' },
  { id: 'community', icon: MessageCircle, title: 'Start a conversation', body: 'Comment on seeds and share posts, replies, likes, and reposts. The feed shares neighbourhoods, never precise seed coordinates.' },
  { id: 'music', icon: Music2, title: 'Find your soundtrack', body: 'Listen to previews from Apple’s catalogue without an Apple Music subscription. Meadow+ members with Apple Music can export their garden to a playlist.' },
]
</script>

<template>
  <main id="main" class="content-page">
    <header class="page-intro"><p class="eyebrow">Made for the world outside</p><h1>A little more discovery.</h1><p class="page-description">Everything begins with a walk. What you find next is up to the people around you.</p></header>
    <section class="editorial-grid feature-grid" aria-label="Meadow features"><article v-for="feature in features" :id="feature.id" :key="feature.id"><component :is="feature.icon" :size="28" /><h2>{{ feature.title }}</h2><p>{{ feature.body }}</p></article></section>
    <NuxtLink to="/signup" class="button button-primary page-cta">Get early access <ArrowRight :size="16" /></NuxtLink>
  </main>
</template>

<style scoped>
.feature-grid { row-gap: 48px; }
article { scroll-margin-top: 32px; }
</style>