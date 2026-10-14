<script setup lang="ts">
import DiscoveryHero from '~/components/DiscoveryHero.vue'
import HomeSections from '~/components/HomeSections.vue'
import { HOME_FAQ } from '~/data/homeFaq'
import { TESTFLIGHT_URL } from '~/utils/appStore'
import { HERO_SKY_DEFAULT } from '~/data/heroSkies'
useMeadowSeo({ title: 'Meadow — Songs left in real places', description: 'Meadow is an iOS app for leaving songs in real places. Seeds show up as mysteries within 500 m; walk within 50 m to hear one and keep it.' })
// The hero sky's still is the page's largest image: fetch it first. The
// media queries must match HeroSky.vue's <picture> exactly, or the browser
// fetches two images.
useHead({
  link: [
    { rel: 'preload', as: 'image', type: 'image/webp', href: `/images/sky/${HERO_SKY_DEFAULT}-800.webp`, media: '(max-width: 600px)', fetchpriority: 'high' },
    { rel: 'preload', as: 'image', type: 'image/webp', href: `/images/sky/${HERO_SKY_DEFAULT}-1920.webp`, media: '(min-width: 601px)', fetchpriority: 'high' },
  ],
})

/**
 * Structured data, so a search result for "plantasong" says Meadow.
 *
 * The domain and the product have different names, which is the one thing
 * search engines cannot infer. WebSite.alternateName ties the two together;
 * MobileApplication states what Meadow is. One @graph, linked by @id, so the
 * publisher is stated once.
 *
 * No offers: Meadow is a TestFlight beta, not on the App Store yet, and /pricing says nothing is
 * charged for, so a price here would be a claim the page does not make. No
 * rating either, for the same reason. The FAQPage is built from HOME_FAQ,
 * the same list the accordion renders.
 */
const homeUrl = `${SITE_URL}/`
const organizationId = `${SITE_URL}/#organization`
useHead({
  script: [
    {
      type: 'application/ld+json',
      innerHTML: JSON.stringify({
        '@context': 'https://schema.org',
        '@graph': [
          {
            '@type': 'Organization',
            '@id': organizationId,
            name: 'Meadow',
            url: homeUrl,
            logo: `${SITE_URL}/apple-touch-icon.png`,
            email: 'admin@plantasong.com',
          },
          {
            '@type': 'WebSite',
            '@id': `${SITE_URL}/#website`,
            name: 'Meadow',
            alternateName: 'Plant a Song',
            url: homeUrl,
            inLanguage: 'en-US',
            publisher: { '@id': organizationId },
          },
          {
            '@type': 'MobileApplication',
            '@id': `${SITE_URL}/#app`,
            name: 'Meadow',
            applicationCategory: 'MusicApplication',
            operatingSystem: 'iOS',
            url: homeUrl,
            image: `${SITE_URL}${DEFAULT_OG_IMAGE}`,
            description: 'Leave a song in a real place. Walk nearby to discover what someone else left behind, and collect it for good.',
            installUrl: TESTFLIGHT_URL,
            publisher: { '@id': organizationId },
          },
          faqPageSchema(HOME_FAQ, homeUrl),
        ],
      }),
    },
  ],
})
</script>

<template>
  <main id="main"><DiscoveryHero /><HomeSections /></main>
</template>