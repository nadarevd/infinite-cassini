<script setup lang="ts">
import type { Component } from "vue";

// The eyebrow pill above a section heading. Tailwind-only on purpose: it is
// new markup, so no legacy selector competes with it.
defineProps<{ icon: Component }>();
</script>

<template>
  <span
    class="inline-flex items-center gap-2 rounded-full border border-[var(--border)] bg-white px-3.5 py-1.5 text-[13px] font-medium text-[var(--muted-foreground)] shadow-[0_1px_2px_#1d2c230f]"
  >
    <component :is="icon" :size="15" class="text-[var(--primary)]" />
    <slot />
  </span>
</template>
