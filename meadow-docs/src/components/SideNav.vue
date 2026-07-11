<script setup>
import { navGroups } from '../nav.js'
import ThemeToggle from './ThemeToggle.vue'

defineProps({
  active: { type: String, default: 'overview' },
})
</script>

<template>
  <nav
    class="sticky top-0 hidden h-dvh self-start overflow-y-auto py-10 pl-1 text-[13.5px] lg:block"
    aria-label="Sections"
  >
    <a
      href="#overview"
      class="mb-4 flex items-center gap-2.5 font-display text-[17px] font-bold text-ink no-underline"
    >
      <span
        class="grid size-[26px] place-items-center rounded-full text-[13px] text-white"
        style="background: radial-gradient(circle at 35% 30%, var(--accent), color-mix(in srgb, var(--accent) 55%, #0a2818))"
        aria-hidden="true"
      >🌱</span>
      Meadow Docs
    </a>

    <ThemeToggle class="mb-2" />

    <template v-for="group in navGroups" :key="group.label">
      <div class="mb-1.5 mt-[18px] text-[11px] font-semibold uppercase tracking-[0.09em] text-faint">
        {{ group.label }}
      </div>
      <a
        v-for="item in group.items"
        :key="item.id"
        :href="'#' + item.id"
        class="my-px block rounded-lg border-l-2 px-2.5 py-[5px] no-underline"
        :class="active === item.id
          ? 'border-accent bg-accent-soft font-semibold text-accent'
          : 'border-transparent text-muted hover:bg-accent-soft hover:text-ink'"
      >
        {{ item.label }}
      </a>
    </template>
  </nav>
</template>
