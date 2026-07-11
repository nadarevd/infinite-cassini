<script setup>
defineProps({
  /** 'on' = active, 'doze' = dormant, 'plan' = planned */
  status: { type: String, default: 'on' },
})

const tones = {
  on: 'text-accent bg-accent-soft',
  doze: 'text-amber bg-amber-soft',
  plan: 'text-faint bg-line/45',
}
</script>

<template>
  <span
    class="inline-flex items-center gap-1.5 whitespace-nowrap rounded-full px-2.5 py-0.5 text-xs font-bold"
    :class="tones[status]"
  >
    <span class="size-[7px] rounded-full bg-current" aria-hidden="true"></span>
    <slot />
  </span>
</template>
