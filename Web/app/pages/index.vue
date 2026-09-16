<script setup lang="ts">
import DiscoveryHero from '~/components/DiscoveryHero.vue'
import HomeSections from '~/components/HomeSections.vue'
useMeadowSeo({ title: 'Meadow — Good music grows here', description: 'A song, left in a real place. Discover music nearby, collect your favorites, and leave a little something for the next person.' })
useHead({
  link: [
    {
      rel: 'preload',
      as: 'image',
      type: 'image/webp',
      href: '/images/meadow-hero-1280.webp',
      imagesrcset: '/images/meadow-hero-800.webp 800w, /images/meadow-hero-1280.webp 1280w, /images/meadow-hero-1920.webp 1920w',
      imagesizes: '100vw',
      fetchpriority: 'high',
    },
  ],
})

/**
 * Structured data, so a search result for "plantasong" says Meadow.
 *
 * The domain and the product have different names, which is the one thing
 * search engines cannot infer. WebSite.alternateName ties the two together;
 * MobileApplication states what Meadow is and what it costs. The prices mirror
 * /pricing — if they change, this changes with them.
 */
useHead({
  script: [
    {
      type: 'application/ld+json',
      innerHTML: JSON.stringify([
        {
          '@context': 'https://schema.org',
          '@type': 'WebSite',
          '@id': `${SITE_URL}/#website`,
          name: 'Meadow',
          alternateName: 'Plant a Song',
          url: `${SITE_URL}/`,
          inLanguage: 'en-US',
        },
        {
          '@context': 'https://schema.org',
          '@type': 'MobileApplication',
          name: 'Meadow',
          applicationCategory: 'MusicApplication',
          operatingSystem: 'iOS',
          url: `${SITE_URL}/`,
          image: `${SITE_URL}${DEFAULT_OG_IMAGE}`,
          description: 'Leave a song in a real place. Walk nearby to discover what someone else left behind, and collect it for good.',
          offers: [
            { '@type': 'Offer', name: 'Meadow', price: '0', priceCurrency: 'USD' },
            { '@type': 'Offer', name: 'Meadow+ monthly', price: '3.99', priceCurrency: 'USD' },
            { '@type': 'Offer', name: 'Meadow+ yearly', price: '24.99', priceCurrency: 'USD' },
          ],
        },
      ]),
    },
  ],
})
</script>

<template>
  <main id="main"><DiscoveryHero /><HomeSections /></main>
</template>