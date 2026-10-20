<script setup lang="ts">
import { ArrowRight } from '@lucide/vue'
useMeadowSeo({ title: 'Join the beta — Meadow', description: 'Meadow is in public beta on TestFlight. Install TestFlight on your iPhone, then open the Meadow invite.' })
</script>

<template>
  <main id="main" class="content-page">
    <header class="page-intro"><p class="eyebrow">Public beta on TestFlight</p><h1>Join the Meadow beta</h1><p class="page-description">Meadow is on the App Store from 4 November 2026. Anyone with an iPhone can try it today through Apple's TestFlight.</p></header>
    <ol class="beta-steps body-copy">
      <li>On your iPhone, install <a class="text-link" href="https://apps.apple.com/app/testflight/id899247664" target="_blank" rel="noopener noreferrer">TestFlight</a> from the App Store. It is free and made by Apple.</li>
      <li>Open the Meadow invite below on the same iPhone and tap Accept, then Install.</li>
      <li>Head outside. Seeds show up on the map when you are nearby.</li>
    </ol>
    <AppStoreLink class="button button-primary page-cta">Join on TestFlight <ArrowRight :size="16" /></AppStoreLink>
    <p class="form-note">iPhone only for now. Collecting is free. Meadow+ is an optional subscription sold by Apple.</p>
    <p class="body-copy">Already using Meadow? <NuxtLink to="/login" class="text-link">Sign in through the iOS app.</NuxtLink></p>
  </main>
</template>

<style scoped>
.beta-steps { max-width: 560px; padding-left: 1.25em; margin: 0 0 28px; display: flex; flex-direction: column; gap: 10px; }
.page-cta { margin-bottom: 14px; }
.form-note { margin: 0 0 32px; }
</style>
