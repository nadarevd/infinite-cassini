<script setup lang="ts">
import { ArrowRight, Check, Mail, Pause, Play } from '@lucide/vue'
import { useGeneralStore } from '~/stores/general'

const general = useGeneralStore()
const email = ref('')
const video = ref<HTMLVideoElement | null>(null)
const section = ref<HTMLElement | null>(null)
const paused = ref(true)
const source = ref<string>()
/**
 * Nothing here loads until the footer is nearly on screen.
 *
 * This sits at the very bottom of every page, and both the still and the
 * CloudFront mp4 were being fetched during the first paint — competing for
 * bandwidth with the hero image the visitor is actually looking at.
 */
const near = ref(false)
let motion: MediaQueryList | undefined
let observer: IntersectionObserver | undefined
async function play() {
  source.value = 'https://d8j0ntlcm91z4.cloudfront.net/user_38xzZboKViGWJOttwIXH07lWA1P/hf_20260328_083109_283f3553-e28f-428b-a723-d639c617eb2b.mp4'
  await nextTick()
  try { await video.value?.play() } catch { paused.value = true }
}
function updateMotion() { if (!near.value) return; if (motion?.matches) video.value?.pause(); else void play() }
onMounted(() => {
  motion = matchMedia('(prefers-reduced-motion: reduce)')
  motion.addEventListener('change', updateMotion)
  // No observer (or no section yet) is not a reason to show nothing: fall back
  // to the old eager behaviour rather than a permanently blank panel.
  if (!section.value || typeof IntersectionObserver === 'undefined') {
    near.value = true
    updateMotion()
    return
  }
  observer = new IntersectionObserver(([entry]) => {
    if (!entry?.isIntersecting) return
    near.value = true
    observer?.disconnect()
    updateMotion()
  }, { rootMargin: '300px' })
  observer.observe(section.value)
})
onBeforeUnmount(() => { motion?.removeEventListener('change', updateMotion); observer?.disconnect() })
/**
 * Newsletter signup.
 *
 * Posts to our own `/api/subscribe`, which talks to Mailchimp with a key that
 * never leaves the server. This used to open a `mailto:` addressed to
 * admin@plantasong.com, which meant a signup only counted if the visitor had
 * a mail client configured, went through with sending it, and somebody then
 * copied the address into Mailchimp by hand.
 *
 * Contacts are added as `pending`, so what arrives next is Mailchimp's
 * confirmation email rather than the welcome. The success copy says so,
 * because an unexplained "check your email" is how people conclude a form is
 * broken and sign up three more times.
 */
const pending = ref(false)
const done = ref(false)

async function subscribe() {
  if (pending.value) return
  pending.value = true
  try {
    await $fetch('/api/subscribe', { method: 'POST', body: { email: email.value } })
    done.value = true
    email.value = ''
  } catch (error: unknown) {
    // `statusMessage` is written for the person; see the server route. Only
    // the generic fallback is ours.
    const message = (error as { data?: { statusMessage?: string } })?.data?.statusMessage
    general.showToast(message ?? "Couldn't sign you up just now. Try again in a minute.")
  } finally {
    pending.value = false
  }
}
</script>

<template>
  <footer class="meadow-footer">
    <section ref="section" class="footer-invitation" aria-labelledby="footer-invitation-title">
      <video ref="video" :src="source" :poster="near ? '/images/footer-poster-1280.jpg' : undefined" muted autoplay loop playsinline preload="metadata" disablepictureinpicture aria-hidden="true" @play="paused = false" @pause="paused = true" />
      <div class="invitation-copy"><h2 id="footer-invitation-title">Your next favorite is<br />somewhere out there.</h2><p>Take a walk. Find a song. Leave one for someone else.<br />A little music can change the way you see a place.</p><AppStoreLink class="button invitation-button">Find your soundtrack <ArrowRight :size="16" /></AppStoreLink></div>
      <button class="footer-motion" :aria-label="paused ? 'Play footer video' : 'Pause footer video'" :title="paused ? 'Play footer video' : 'Pause footer video'" @click="paused ? play() : video?.pause()"><Play v-if="paused" :size="16" /><Pause v-else :size="16" /></button>
    </section>
    <div class="footer-content">
      <div class="footer-columns">
        <div class="footer-about"><NuxtLink to="/" class="brand" aria-label="Meadow home"><img src="/meadow-logo.svg" alt="Meadow" width="154" height="36" /></NuxtLink><p>A song, left in a real place.<br />Music connects us.<br />Places bring us together.</p><a href="mailto:admin@plantasong.com" class="contact-link"><Mail :size="16" /> Say hello</a></div>
        <nav aria-label="Footer company links"><h3>Meadow</h3><NuxtLink to="/">Home</NuxtLink><NuxtLink to="/product">The app</NuxtLink><NuxtLink to="/pricing">Pricing</NuxtLink><NuxtLink to="/team">Team</NuxtLink><NuxtLink to="/resources">Contact</NuxtLink></nav>
        <nav aria-label="Footer product links"><h3>Explore</h3><NuxtLink to="/product">The app</NuxtLink><NuxtLink to="/examples">Ways to wander</NuxtLink><NuxtLink to="/resources">Questions & answers</NuxtLink><AppStoreLink>Get Meadow</AppStoreLink><a class="discord-link" v-bind="DISCORD_LINK_ATTRS"><BaseDiscordIcon :size="15" /> Discord community</a></nav>
        <form class="footer-newsletter" @submit.prevent="subscribe"><h3>Stay in the loop</h3><p>A little news from Meadow.<br />Be first to hear when it’s time to head outside.</p><label for="footer-email" class="visually-hidden">Email address for launch updates</label><div v-if="done" class="newsletter-done" role="status"><Check :size="16" /> <span>Check your inbox and confirm, and you’re on the list.</span></div><div v-else class="newsletter-input"><input id="footer-email" v-model="email" type="email" autocomplete="email" placeholder="Email address" required :disabled="pending" /><button type="submit" :disabled="pending">{{ pending ? 'Signing up…' : 'Subscribe' }} <ArrowRight v-if="!pending" :size="15" /></button></div></form>
      </div>
      <div class="footer-legal"><span>Meadow. Made for the world outside.</span><div><NuxtLink to="/privacy">Privacy Policy</NuxtLink><NuxtLink to="/terms">Terms of Use</NuxtLink><a href="mailto:admin@plantasong.com">Contact</a></div></div>
    </div>
  </footer>
</template>

<style scoped>
.meadow-footer { margin-top: auto; background: #f5f6f3; border-top: 1px solid #e5e9e1; }
.footer-invitation { position: relative; isolation: isolate; min-height: 370px; display: grid; place-items: center; overflow: hidden; padding: 64px 24px; text-align: center; color: #193b29; background: #dbecd0; }
.footer-invitation video { position: absolute; inset: 0; width: 100%; height: 100%; object-fit: cover; object-position: center 48%; z-index: -2; }
.footer-invitation::before { content: ''; position: absolute; inset: 0; z-index: -1; background: #f6ffe67a; }
.invitation-copy h2 { font-size: 38px; font-weight: 500; line-height: 1.15; text-wrap: balance; }
.invitation-copy p { font-size: 14px; line-height: 1.8; margin: 20px 0; }
.invitation-button { background: #fff; color: #243c29; padding: 12px 24px; }
.invitation-button:hover { background: #edfacd; }
.footer-motion { position: absolute; bottom: 20px; right: 24px; width: 36px; height: 36px; display: grid; place-items: center; border: 1px solid #ffffffa0; border-radius: 50%; background: #ffffff80; color: #23432a; }
.footer-content { max-width: 1152px; margin: 0 auto; padding: 64px 32px 24px; }
.footer-columns { display: grid; grid-template-columns: 1.3fr .7fr .9fr 1.5fr; gap: 32px; }
h3 { font-size: 16px; font-weight: 500; margin: 0 0 22px; color: #26322a; }
.footer-about p, .footer-newsletter p { font-size: 12px; line-height: 1.9; color: #778073; margin: 20px 0; }
.footer-newsletter p { margin: 0 0 18px; }
nav { display: flex; flex-direction: column; align-items: flex-start; gap: 15px; }
nav h3 { margin-bottom: 7px; }
nav a, nav button, .contact-link { font-size: 12px; color: #6e796b; }
a:hover { color: #389e4b; }
.contact-link, .discord-link { display: inline-flex; gap: 9px; align-items: center; }
.newsletter-done { display: flex; align-items: flex-start; gap: 9px; padding: 11px 14px; border: 1px solid #cfe3cd; border-radius: 16px; background: #f3f9f1; color: #2f7a3c; font-size: 13px; line-height: 1.5; }
.newsletter-done svg { flex-shrink: 0; margin-top: 1px; }
.newsletter-input button:disabled { opacity: 0.6; cursor: default; }
.newsletter-input input:disabled { color: #98a399; }
.newsletter-input { display: flex; align-items: center; border: 1px solid #dce1d7; border-radius: 999px; padding: 5px; background: #fff; transition: border-color 150ms; }
/* The field and the button are one control as far as the eye is concerned, so
   the focus ring belongs to the container. The input's own ring is removed only
   because this replaces it — never leave a control with no focus indicator. */
.newsletter-input:focus-within { border-color: #389e4b; }
.newsletter-input input:focus-visible { outline: none; }
/* The button keeps its own indicator, inset and white, so it reads against the
   green fill instead of spilling outside the pill. */
.newsletter-input button:focus-visible { outline: 2px solid #fff; outline-offset: -4px; }
input { width: 100%; min-width: 0; border: 0; background: transparent; padding: 9px 12px; font-size: 14px; color: #263a29; border-radius: 99px; }
.newsletter-input button { border: 0; border-radius: 99px; background: #389e4b; color: white; display: flex; align-items: center; gap: 8px; padding: 12px 15px; font-size: 12px; flex-shrink: 0; }
.footer-legal { margin-top: 56px; padding: 18px 20px; background: #ffffff90; border-radius: 6px; display: flex; justify-content: space-between; gap: 20px; font-size: 10px; color: #838b7e; }
.footer-legal > div { display: flex; gap: 26px; }
.visually-hidden { position: absolute; width: 1px; height: 1px; overflow: hidden; clip-path: inset(50%); white-space: nowrap; }
@media (max-width: 1023px) { .footer-columns { grid-template-columns: 1.3fr 1fr 1fr; }.footer-newsletter { grid-column: 1 / -1; max-width: 440px; } }
@media (max-width: 767px) { .footer-content { padding: 40px 24px 24px; }.footer-columns { grid-template-columns: 1fr 1fr; gap: 32px 22px; }.footer-about { grid-column: 1 / -1; }.footer-invitation { padding: 56px 24px; }.invitation-copy h2 { font-size: 30px; }.invitation-copy p { font-size: 13px; }.footer-legal { flex-direction: column; padding: 16px; margin-top: 32px; }.footer-legal > div { flex-wrap: wrap; gap: 20px; } }
</style>