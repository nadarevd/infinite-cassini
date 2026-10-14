<script setup lang="ts">
import { ArrowRight, Check, Copy, Sparkles } from '@lucide/vue'
import { logBetaEvent, readBetaAttribution, type BetaAttribution } from '~/utils/betaAttribution'

/**
 * The page every outbound post links to (plantasong.com/beta?utm_…&ref=…).
 *
 * It is /signup with two counts and a promise: a visit, and a tap on the
 * TestFlight button, each with the link's tags, sent to Meadow's own server
 * (see ~/utils/betaAttribution for what is and is not sent). The button is a
 * plain link, so without JavaScript it still opens TestFlight; only the
 * counts are lost. The tags are read in the browser, not at render time,
 * because the page is prerendered and the query is not part of it.
 */
useMeadowSeo({
  title: 'Join the beta — Meadow',
  description: 'Meadow is in public beta on TestFlight in Toronto. Join before paid launch and keep Meadow+ for as long as Meadow offers it.',
})

const api = useRuntimeConfig().public.meadowApi
const attribution = ref<BetaAttribution | null>(null)

// The address bar, not useRoute(), and only once Nuxt is ready: on the
// prerendered page the router hydrates with the path it was rendered at (no
// query) and briefly writes that into the address bar, restoring the real
// one after mount. Reading in onMounted saw no tags at all.
function fromAddress(): BetaAttribution {
  return readBetaAttribution(Object.fromEntries(new URLSearchParams(window.location.search)))
}

onNuxtReady(() => {
  attribution.value = fromAddress()
  logBetaEvent(api, 'visit', attribution.value)
})

// The invite block only renders once the tags are read in the browser, so
// the button always has JavaScript behind it; the code itself stays plain,
// selectable text for anyone who copies it by hand.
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

function joined() {
  logBetaEvent(api, 'testflight_click', attribution.value ?? fromAddress())
}
</script>

<template>
  <main id="main" class="content-page">
    <header class="page-intro">
      <p class="eyebrow">Public beta on TestFlight</p>
      <h1>Every song has a place.</h1>
      <p class="page-description">
        Meadow puts songs on the map. Plant one where it belongs, and walk to find the ones other
        people left. You can't listen from the couch: you have to be there. The beta is live in Toronto.
      </p>
    </header>

    <aside class="beta-promise" aria-label="Meadow+ for beta planters">
      <Sparkles :size="18" aria-hidden="true" />
      <p><strong>Join before paid launch and keep Meadow+.</strong> Everyone who joins before paid launch keeps Meadow+ for as long as Meadow offers it.</p>
    </aside>

    <ol class="beta-steps body-copy">
      <li>On your iPhone, install <a class="text-link" href="https://apps.apple.com/app/testflight/id899247664" target="_blank" rel="noopener noreferrer">TestFlight</a> from the App Store. It is free and made by Apple.</li>
      <li>Open the Meadow invite below on the same iPhone and tap Accept, then Install.</li>
      <li>Head outside. Seeds show up on the map when you are nearby.</li>
    </ol>

    <p v-if="attribution?.ref" class="beta-invite body-copy">
      A friend sent you. When you sign up, enter their invite code <strong class="beta-code">{{ attribution.ref }}</strong>
      <button type="button" class="beta-copy" :aria-label="`Copy invite code ${attribution.ref}`" @click="copyCode">
        <Check v-if="copyStatus === 'Copied'" :size="14" aria-hidden="true" /><Copy v-else :size="14" aria-hidden="true" />
        {{ copyStatus === 'Copied' ? 'Copied' : 'Copy code' }}
      </button>
      <span class="visually-hidden" role="status" aria-live="polite">{{ copyStatus }}</span>
    </p>

    <AppStoreLink class="button button-primary page-cta" @click="joined">Join on TestFlight <ArrowRight :size="16" /></AppStoreLink>
    <p class="form-note">iPhone only for now. Collecting is free, and the beta has nothing to buy.</p>
    <p class="form-note">This page counts visits and taps on the button, with the link's campaign tags. No cookies, no IP address, nothing about you, and nothing at all if your browser asks not to be tracked. <NuxtLink to="/privacy#website" class="text-link">Privacy</NuxtLink></p>
  </main>
</template>

<style scoped>
.beta-promise {
  display: flex;
  gap: 12px;
  align-items: flex-start;
  max-width: 560px;
  margin: 0 0 28px;
  padding: 16px 18px;
  border-radius: 20px;
  background: color-mix(in srgb, var(--accent) 12%, transparent);
  color: var(--primary);
}
.beta-promise p { margin: 0; }
.beta-promise svg { flex: none; margin-top: 3px; }
.beta-steps { max-width: 560px; padding-left: 1.25em; margin: 0 0 28px; display: flex; flex-direction: column; gap: 10px; }
.beta-invite { max-width: 560px; margin: 0 0 20px; }
.beta-code { font-family: ui-monospace, SFMono-Regular, Menlo, monospace; letter-spacing: 0.08em; }
.beta-copy {
  display: inline-flex; align-items: center; gap: 6px; margin-left: 10px; padding: 6px 12px;
  border: 1px solid color-mix(in srgb, var(--primary) 30%, transparent); border-radius: 999px;
  background: transparent; color: var(--primary); font: inherit; font-size: 0.875rem; cursor: pointer;
  vertical-align: middle;
}
.beta-copy:hover { background: color-mix(in srgb, var(--accent) 12%, transparent); }
.beta-copy:focus-visible { outline: 2px solid var(--primary); outline-offset: 2px; }
.visually-hidden { position: absolute; width: 1px; height: 1px; overflow: hidden; clip: rect(0 0 0 0); white-space: nowrap; }
.page-cta { margin-bottom: 14px; }
.form-note { max-width: 560px; margin: 0 0 16px; }
</style>
