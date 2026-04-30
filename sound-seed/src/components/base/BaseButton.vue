<template>
  <button
    :type="type"
    :disabled="disabled || loading"
    class="inline-flex items-center justify-center gap-3 border font-semibold uppercase transition"
    :class="buttonClasses"
    :aria-busy="loading ? 'true' : 'false'"
  >
    <slot name="icon" />
    <span>
      <slot />
    </span>
  </button>
</template>

<script setup lang="ts">
import { computed } from 'vue';

const props = withDefaults(defineProps<{
  type?: 'button' | 'submit' | 'reset';
  disposition?: 'affirmative' | 'destructive' | 'neutral';
  size?: 'sm' | 'md' | 'lg';
  disabled?: boolean;
  loading?: boolean;
  fullWidth?: boolean;
}>(), {
  type: 'button',
  disposition: 'neutral',
  size: 'md',
  disabled: false,
  loading: false,
  fullWidth: true,
});

const sizeClasses = computed(() => {
  if (props.size === 'sm') return 'h-11 px-4 text-[14px] tracking-[0.12em]';
  if (props.size === 'lg') return 'h-16 px-6 text-[24px] tracking-[0.16em]';
  return 'h-14 px-5 text-[16px] tracking-[0.14em]';
});

const dispositionClasses = computed(() => {
  if (props.disposition === 'affirmative') {
    return 'border-[#0f9f37] bg-ss-green text-black hover:brightness-105';
  }

  if (props.disposition === 'destructive') {
    return 'border-[#a32020] bg-[#2a1010] text-[#ffd6d6] hover:bg-[#3a1717]';
  }

  return 'border-ss-hairline bg-ss-surface1 text-white hover:bg-white/[0.04]';
});

const buttonClasses = computed(() => [
  props.fullWidth ? 'w-full' : 'w-auto',
  sizeClasses.value,
  dispositionClasses.value,
  (props.disabled || props.loading) ? 'cursor-not-allowed opacity-55' : 'active:scale-[0.992]',
]);
</script>
