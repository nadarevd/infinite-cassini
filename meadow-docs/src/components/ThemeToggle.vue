<script setup>
import { ref } from 'vue'

const isDark = ref(document.documentElement.classList.contains('dark'))

function toggle() {
  isDark.value = !isDark.value
  document.documentElement.classList.toggle('dark', isDark.value)
  try {
    localStorage.setItem('meadow-docs-theme', isDark.value ? 'dark' : 'light')
  } catch (e) {}
}
</script>

<template>
  <button
    type="button"
    class="inline-flex cursor-pointer items-center gap-1.5 rounded-full border border-line bg-raise px-3 py-1.5 text-xs font-semibold text-muted hover:text-ink"
    :aria-label="isDark ? 'Switch to light theme' : 'Switch to dark theme'"
    @click="toggle"
  >
    <span aria-hidden="true">{{ isDark ? '☀️' : '🌙' }}</span>
    {{ isDark ? 'Light' : 'Dark' }}
  </button>
</template>
