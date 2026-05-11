<template>
  <button
    :type="type"
    :disabled="disabled || loading"
    class="group relative inline-flex items-center justify-center overflow-hidden border font-mono font-semibold uppercase transition duration-150"
    :class="buttonClasses"
    :aria-busy="loading ? 'true' : 'false'"
  >
    <span class="pointer-events-none absolute inset-x-[1px] top-[1px] h-px bg-white/[0.06]" />
    <span class="pointer-events-none absolute inset-y-0 left-0 w-[2px]" :class="accentRailClasses" />

    <span class="relative z-[1] flex items-center justify-center gap-2.5">
      <slot name="icon" />
      <span>
        <slot />
      </span>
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
  if (props.size === 'sm') return 'h-9 px-3 text-[11px] tracking-[0.12em]';
  if (props.size === 'lg') return 'h-12 px-5 text-[13px] tracking-[0.14em]';
  return 'h-11 px-4 text-[12px] tracking-[0.12em]';
});

const dispositionClasses = computed(() => {
  if (props.disposition === 'affirmative') {
    return 'border-meadow-lineStrong bg-[linear-gradient(180deg,rgba(18,18,18,0.98),rgba(14,14,14,0.98))] text-meadow-text shadow-[0_14px_28px_rgba(0,0,0,0.26)] hover:border-meadow-lush/60 hover:bg-meadow-panel2';
  }

  if (props.disposition === 'destructive') {
    return 'border-[rgba(225,91,100,0.28)] bg-[linear-gradient(180deg,rgba(28,12,14,0.98),rgba(18,10,11,0.98))] text-[#ffd6d8] hover:border-[rgba(225,91,100,0.42)]';
  }

  return 'border-meadow-line bg-[linear-gradient(180deg,rgba(18,18,18,0.98),rgba(14,14,14,0.98))] text-meadow-text hover:border-meadow-lineStrong hover:bg-meadow-panel';
});

const accentRailClasses = computed(() => {
  if (props.disposition === 'affirmative') {
    return 'bg-gradient-to-b from-meadow-lush to-meadow-lushBright';
  }

  if (props.disposition === 'destructive') {
    return 'bg-meadow-danger';
  }

  return 'bg-meadow-lineStrong';
});

const buttonClasses = computed(() => [
  props.fullWidth ? 'w-full' : 'w-auto',
  sizeClasses.value,
  dispositionClasses.value,
  (props.disabled || props.loading) ? 'cursor-not-allowed opacity-55' : 'active:scale-[0.985]',
]);
</script>
