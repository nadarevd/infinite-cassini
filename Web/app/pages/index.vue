<script setup lang="ts">
import DiscoveryHero from '~/components/DiscoveryHero.vue'
import HomeSections from '~/components/HomeSections.vue'
useSeoMeta({ title: 'Meadow — Good music grows here', description: 'A song, left in a real place. Discover music nearby, collect your favorites, and leave a little something for the next person.', themeColor: '#389E4B' })
useHead({ link: [{ rel: 'preload', as: 'image', href: '/images/meadow-video-poster.jpg' }] })
</script>

<template>
  <main id="main"><DiscoveryHero /><HomeSections /></main>
</template>