<script setup lang="ts">
import DiscoveryHero from '~/components/DiscoveryHero.vue'
import HomeSections from '~/components/HomeSections.vue'
import { HOME_FAQ } from '~/data/homeFaq'
import { CTA_URL } from '~/utils/appStore'
import { HERO_SKY_PICK_SCRIPT } from '~/data/heroSkies'
import { Check, Copy } from '@lucide/vue'
import { logBetaEvent, readBetaAttribution, type BetaAttribution } from '~/utils/betaAttribution'
useMeadowSeo({ title: 'Meadow', description: 'Plant a song in a place that means something to you. Walk to the songs people leave nearby. No charts, no algorithms, just people sharing music on Meadow.' })
// Pick the hero sky before first paint (see app/data/heroSkies.ts).
useHead({ script: [{ key: 'hero-sky', innerHTML: HERO_SKY_PICK_SCRIPT, tagPosition: 'head', tagPriority: 'critical' }] })

/**
 * Structured data, so a search result for "plantasong" says Meadow.
 *
 * The domain and the product have different names, which is the one thing
 * search engines cannot infer. WebSite.alternateName ties the two together;
 * MobileApplication states what Meadow is. One @graph, linked by @id, so the
 * publisher is stated once.
 *
 * No offers: the app itself is free (Meadow+ is an in-app subscription), and
 * installUrl is the App Store listing (CTA_URL). The free offer is stated so
 * search engines can show "Free"; Meadow+ is an in-app subscription and is
 * not listed as an offer. No rating until the App Store shows one. The FAQPage is built from HOME_FAQ,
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
            email: 'support@plantasong.com',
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
            operatingSystem: 'iOS 26.2 or later',
            url: homeUrl,
            image: `${SITE_URL}${DEFAULT_OG_IMAGE}`,
            description: 'Leave a song in a real place. Walk nearby to discover what someone else left behind, and collect it for good.',
            installUrl: CTA_URL,
            downloadUrl: CTA_URL,
            datePublished: '2026-12-15',
            softwareVersion: '1.2.2',
            offers: { '@type': 'Offer', price: '0', priceCurrency: 'USD' },
            publisher: { '@id': organizationId },
          },
          faqPageSchema(HOME_FAQ, homeUrl),
        ],
      }),
    },
  ],
})

/*
 * Invite links from the app now point here (/?ref=CODE&utm_…) instead of
 * /download. Read them the same way /download does: from the address bar once Nuxt
 * is ready, logged with logBetaEvent. Only a visit that carries a tag or an
 * invite code is counted, so plain home page traffic sends nothing.
 */
const api = useRuntimeConfig().public.meadowApi
const attribution = ref<BetaAttribution | null>(null)
onNuxtReady(() => {
  const a = readBetaAttribution(Object.fromEntries(new URLSearchParams(window.location.search)))
  if (Object.values(a).some(Boolean)) {
    attribution.value = a
    logBetaEvent(api, 'visit', a)
  }
})
const copyStatus = ref('')
async function copyCode() {
  const code = attribution.value?.ref
  if (!code) return
  try {
    await navigator.clipboard.writeText(code)
    copyStatus.value = 'Copied'
  } catch {
    copyStatus.value = 'Select the code to copy it'
  }
  setTimeout(() => { copyStatus.value = '' }, 2500)
}
</script>

<template>
  <main id="main">
    <DiscoveryHero />
    <p v-if="attribution?.ref" class="home-invite">
      A friend sent you. When you sign up, enter their invite code <strong class="home-code">{{ attribution.ref }}</strong>
      <button type="button" class="home-copy" :aria-label="`Copy invite code ${attribution.ref}`" @click="copyCode">
        <Check v-if="copyStatus === 'Copied'" :size="14" aria-hidden="true" /><Copy v-else :size="14" aria-hidden="true" />
        {{ copyStatus === 'Copied' ? 'Copied' : 'Copy code' }}
      </button>
      <span class="visually-hidden" role="status" aria-live="polite">{{ copyStatus }}</span>
    </p>
    <HomeSections />
  </main>
</template>

<style scoped>
.home-invite { margin: 24px auto; padding: 0 16px; max-width: 560px; font-size: 15px; text-align: center; }
.home-code { font-family: ui-monospace, SFMono-Regular, Menlo, monospace; letter-spacing: 0.08em; }
.home-copy {
  display: inline-flex; align-items: center; gap: 6px; margin-left: 10px; padding: 6px 12px;
  border: 1px solid color-mix(in srgb, var(--primary) 30%, transparent); border-radius: 999px;
  background: transparent; color: var(--primary); font: inherit; font-size: 0.875rem; cursor: pointer;
  vertical-align: middle;
}
.visually-hidden { position: absolute; width: 1px; height: 1px; overflow: hidden; clip: rect(0 0 0 0); white-space: nowrap; }
</style>