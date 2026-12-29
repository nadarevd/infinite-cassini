<script setup lang="ts">
import { Mail, ShieldCheck, FileText } from '@lucide/vue'
useMeadowSeo({ title: 'Resources & support — Meadow', description: 'Get in touch with Meadow, read our privacy policy, and find answers to common questions.' })
const questions = [
  { question: 'Do I need Apple Music?', answer: 'No. Meadow plays 30-second previews from Apple’s free catalogue, which needs no subscription. To hear the whole song, open it in Apple Music from the seed.' },
  { question: 'Can I listen to full songs?', answer: 'Meadow plays 30-second previews, not full recordings. It does not host or sell music.' },
  { question: 'Can I explore seeds in another city?', answer: 'Seeds appear on your map as mysteries once you are within 500 metres, and reveal their song within 50 metres. Further away, rustling grass shows where seeds are and the compass points to the nearest one, in any city.' },
  { question: 'Where can I get Meadow?', answer: 'Meadow is free on the App Store, for iPhone with iOS 26.2 or later. Tap Get Meadow anywhere on this site, or search for Meadow in the App Store.' },
]
</script>

<template>
  <main id="main" class="content-page">
    <header class="page-intro"><p class="eyebrow">Support</p><h1>Resources & support</h1><p class="page-description">Email us with questions, bug reports, or feedback. The privacy policy, terms, and common questions are below.</p></header>
    <section class="editorial-grid" aria-label="Support and policies">
      <article><Mail :size="28" /><h2>Say hello</h2><p>Reach the Meadow team with questions or feedback.</p><a class="text-link" href="mailto:support@plantasong.com">support@plantasong.com</a></article>
      <article><ShieldCheck :size="28" /><h2>Your privacy</h2><p>Read how Meadow handles your information and location.</p><NuxtLink class="text-link" to="/privacy">Read the privacy policy</NuxtLink></article>
      <article><FileText :size="28" /><h2>The essentials</h2><p>Our published terms cover your use of Meadow.</p><NuxtLink class="text-link" to="/terms">Read the terms of use</NuxtLink></article>
    </section>
    <section class="questions" aria-labelledby="questions-title"><h2 id="questions-title">Good to know</h2><BaseFAQAccordion :items="questions" /></section>
  </main>
</template>

<style scoped>
.questions { max-width: 720px; margin-top: 72px; }
.questions h2 { margin-bottom: 24px; }
.text-link { font-size: 14px; overflow-wrap: anywhere; }
</style>