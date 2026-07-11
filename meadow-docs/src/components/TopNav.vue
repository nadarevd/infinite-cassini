<script setup>
import { flatNav } from '../nav.js'
import ThemeToggle from './ThemeToggle.vue'

defineProps({
  active: { type: String, default: 'overview' },
})
</script>

<template>
  <nav
    class="scrollbar-none sticky top-0 z-20 flex gap-2 overflow-x-auto border-b border-line bg-ground/90 px-4 py-3 backdrop-blur-md lg:hidden"
    aria-label="Sections"
  >
    <ThemeToggle class="shrink-0" />
    <a
      v-for="item in flatNav"
      :key="item.id"
      :href="'#' + item.id"
      class="shrink-0 whitespace-nowrap rounded-full border px-3 py-1.5 text-[13px] no-underline"
      :class="active === item.id
        ? 'border-accent/35 bg-accent-soft font-semibold text-accent'
        : 'border-line bg-raise text-muted'"
    >
      {{ item.label }}
    </a>
  </nav>
</template>

<style scoped>
.scrollbar-none {
  scrollbar-width: none;
}
.scrollbar-none::-webkit-scrollbar {
  display: none;
}
</style>
