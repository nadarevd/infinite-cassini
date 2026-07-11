<script setup>
defineProps({
  icon: { type: String, default: '🌱' },
  title: { type: String, default: '' },
  warn: { type: Boolean, default: false },
})
</script>

<template>
  <div
    class="my-[18px] grid grid-cols-[auto_1fr] gap-3 rounded-[14px] border px-4 py-3.5 text-[14.5px]"
    :class="warn
      ? 'border-amber/30 bg-amber-soft'
      : 'border-accent/25 bg-accent-soft'"
  >
    <span class="text-base leading-normal" :class="warn ? 'text-amber' : ''" aria-hidden="true">{{ icon }}</span>
    <div class="callout-body">
      <b v-if="title" class="mb-0.5 block">{{ title }}</b>
      <slot />
    </div>
  </div>
</template>

<style scoped>
.callout-body :deep(p) {
  margin: 4px 0;
}
</style>
