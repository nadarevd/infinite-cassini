<script setup lang="ts">
/** The code from a friend's link, to type in at sign-up. */
import { Check, Copy } from '@lucide/vue'

const props = defineProps<{ code: string }>()

const copyStatus = ref('')
async function copyCode() {
  try {
    await navigator.clipboard.writeText(props.code)
    copyStatus.value = 'Copied'
  } catch {
    copyStatus.value = 'Select the code to copy it'
  }
  setTimeout(() => { copyStatus.value = '' }, 2500)
}
</script>

<template>
  <p class="invite">
    A friend sent you. When you sign up, enter their invite code <strong>{{ code }}</strong>
    <button type="button" :aria-label="`Copy invite code ${code}`" @click="copyCode">
      <Check v-if="copyStatus === 'Copied'" :size="15" aria-hidden="true" /><Copy v-else :size="15" aria-hidden="true" />
      {{ copyStatus === 'Copied' ? 'Copied' : 'Copy code' }}
    </button>
    <span class="sr" role="status" aria-live="polite">{{ copyStatus }}</span>
  </p>
</template>

<style scoped>
.invite { max-width: 34em; margin: 0 auto; padding: 0 24px; font-size: 17px; line-height: 2; text-align: center; text-wrap: balance; }
strong { font-family: ui-monospace, SFMono-Regular, Menlo, monospace; letter-spacing: 0.08em; }
button { display: inline-flex; align-items: center; gap: 6px; min-height: 40px; margin-left: 8px; padding: 0 8px; border: 0; background: none; color: inherit; font-weight: 600; text-decoration: underline dotted; text-underline-offset: 5px; }
.sr { position: absolute; width: 1px; height: 1px; overflow: hidden; clip: rect(0 0 0 0); white-space: nowrap; }
</style>
