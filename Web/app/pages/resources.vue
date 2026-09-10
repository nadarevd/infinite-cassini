<script setup lang="ts">
import { Mail, ShieldCheck, FileText } from '@lucide/vue'
useSeoMeta({ title: 'Resources & support — Meadow', description: 'Get in touch with Meadow, read our privacy policy, and find answers to common questions.' })
const questions = [
  { question: 'Do I need Apple Music?', answer: 'No. The Preview Catalog works without an Apple Music subscription. An Apple Music subscription is needed for the Apple Music catalogue provider and playlist export.' },
  { question: 'Can I listen to full songs?', answer: 'Meadow plays 30-second previews, not full recordings. It does not host or sell music.' },
  { question: 'Can I explore seeds in another city?', answer: 'You need to be physically within 200 metres to discover a seed. You cannot browse distant seeds remotely.' },
  { question: 'Where can I get Meadow?', answer: 'Meadow is coming to iOS. There is no public App Store listing yet. You can request launch updates on the Sign Up page.' },
]
</script>

<template>
  <main id="main" class="content-page">
    <header class="page-intro"><p class="eyebrow">A little help along the way</p><h1>Resources & support</h1><p class="page-description">Questions, feedback, or a story worth sharing? We would love to hear from you.</p></header>
    <section class="editorial-grid" aria-label="Support and policies">
      <article><Mail :size="28" /><h2>Say hello</h2><p>Reach the Meadow team with questions or feedback.</p><a class="text-link" href="mailto:admin@plantasong.com">admin@plantasong.com</a></article>
      <article><ShieldCheck :size="28" /><h2>Your privacy</h2><p>Read how Meadow handles your information and location.</p><a class="text-link" href="https://plantasong.com/privacy">Read the privacy policy</a></article>
      <article><FileText :size="28" /><h2>The essentials</h2><p>Our published terms cover your use of Meadow.</p><a class="text-link" href="https://plantasong.com/terms">Read the terms of use</a></article>
    </section>
    <section class="questions" aria-labelledby="questions-title"><h2 id="questions-title">Good to know</h2><details v-for="question in questions" :key="question.question"><summary>{{ question.question }}</summary><p class="body-copy">{{ question.answer }}</p></details></section>
  </main>
</template>

<style scoped>
.questions { max-width: 720px; margin-top: 72px; }
.questions h2 { margin-bottom: 24px; }
details { border-top: 1px solid var(--border); padding: 20px 0; }
summary { cursor: pointer; font-size: 15px; line-height: 1.6; }
.text-link { font-size: 14px; overflow-wrap: anywhere; }
</style>