<script setup lang="ts">
useMeadowSeo({ title: 'Get Meadow — Meadow', description: 'Meadow is free on the App Store for iPhone. Download it, create an account, and walk to the songs people left near you.' })
</script>

<template>
  <main id="main" class="content-page">
    <header class="page-intro"><p class="eyebrow">Free on the App Store</p><h1 class="shout">Get Meadow</h1><p class="page-description">Meadow is on the App Store for iPhone with iOS 26.2 or later. Accounts are made in the app, so there is nothing to sign up for here.</p></header>
    <ol class="get-steps body-copy">
      <li>Download Meadow from the App Store on your iPhone.</li>
      <li>Open it and create your account, with Apple or with your email. If a friend gave you an invite code, enter it there.</li>
      <li>Head outside. Seeds show up on the map when you are nearby.</li>
    </ol>
    <AppStoreBadge class="page-cta" />
    <p class="form-note">iPhone only for now. Collecting is free. Meadow+ is an optional subscription sold by Apple.</p>
    <p class="body-copy">Already using Meadow? <NuxtLink to="/login" class="text-link">Sign in through the iOS app.</NuxtLink></p>
  </main>
</template>

<style scoped>
.get-steps { max-width: 560px; padding-left: 1.25em; margin: 0 0 28px; display: flex; flex-direction: column; gap: 10px; }
.page-cta { margin-bottom: 14px; }
.form-note { margin: 0 0 32px; }
</style>
