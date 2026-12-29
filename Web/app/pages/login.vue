<script setup lang="ts">
import { ArrowRight } from '@lucide/vue'
useMeadowSeo({ title: 'Login — Meadow', description: 'Sign in to your Meadow account in the iOS app.', noindex: true })
</script>

<template>
  <main id="main" class="content-page">
    <header class="page-intro"><p class="eyebrow">Welcome back</p><h1 class="shout">Your garden is in the app.</h1><p class="page-description">Open Meadow on your iPhone to sign in, find nearby seeds, and return to your collection. Web sign-in is not available.</p></header>
    <section class="editorial-grid" aria-label="Account help">
      <article><h2>Already have Meadow?</h2><p>Open the iOS app and sign in with your Meadow email address and password.</p></article>
      <article><h2>Forgot your password?</h2><p>Choose the password-reset option on the app’s sign-in screen. Follow the link in your reset email to choose a new password.</p></article>
      <article><h2>Need a hand?</h2><p>Contact us for help with your account.</p><a class="text-link" href="mailto:support@plantasong.com">Email support <ArrowRight :size="14" /></a></article>
    </section>
    <AppStoreLink class="button button-ghost page-cta">Get Meadow <ArrowRight :size="16" /></AppStoreLink>
  </main>
</template>