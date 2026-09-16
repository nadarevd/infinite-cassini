<script setup lang="ts">
import { ArrowRight } from '@lucide/vue'
useMeadowSeo({ title: 'Get early access — Meadow', description: 'Request launch updates for Meadow on iOS.' })
const email = ref('')
function requestAccess() {
  const subject = encodeURIComponent('Meadow launch updates')
  const body = encodeURIComponent(`Hi Meadow,\n\nPlease let me know when Meadow launches on iOS.\n\nMy email: ${email.value}`)
  window.location.href = `mailto:admin@plantasong.com?subject=${subject}&body=${body}`
}
</script>

<template>
  <main id="main" class="content-page">
    <header class="page-intro"><p class="eyebrow">A little closer to launch</p><h1>Your next discovery is nearby.</h1><p class="page-description">Meadow is coming to iOS. Leave us your email to request launch updates, and be part of what grows in your neighbourhood.</p></header>
    <form class="signup-form" @submit.prevent="requestAccess">
      <label for="email">Email address</label>
      <input id="email" v-model="email" type="email" autocomplete="email" placeholder="you@example.com" required />
      <button type="submit" class="button button-primary">Request launch updates <ArrowRight :size="16" /></button>
      <p class="form-note">Opens your email app so you can send your request. This website does not save your email or create an account.</p>
    </form>
    <p class="body-copy">Already using Meadow? <NuxtLink to="/login" class="text-link">Sign in through the iOS app.</NuxtLink></p>
  </main>
</template>

<style scoped>
.signup-form { max-width: 440px; display: flex; flex-direction: column; gap: 12px; margin-bottom: 32px; }
label { font-size: 13px; font-weight: 500; }
input { width: 100%; border: 1px solid #cdd5cd; background: white; border-radius: 6px; min-height: 50px; padding: 12px; font-size: 16px; }
.signup-form .button { min-height: 48px; margin-top: 6px; }
.form-note { margin: 0; }
</style>