<template>
  <button
    type="button"
    class="inline-flex min-h-[42px] items-center gap-3 border border-ss-hairline bg-ss-surface px-3 font-mono text-[0.7rem] uppercase tracking-[0.14em] transition duration-150"
    :class="buttonClasses"
    role="switch"
    :aria-checked="modelValue ? 'true' : 'false'"
    :aria-label="computedAriaLabel"
    :disabled="disabled"
    @click="toggle"
  >
    <span>{{ modelValue ? onLabel : offLabel }}</span>

    <span
      class="relative flex h-5 w-10 items-center border border-ss-hairline bg-ss-surface2 p-[2px] transition duration-150"
      :class="modelValue ? 'border-transparent bg-gradient-to-r from-meadow-lush via-[#1ca870] to-meadow-lushBright' : ''"
      aria-hidden="true"
    >
      <span
        class="h-full w-4 bg-[#f5f2eb] transition duration-150"
        :class="modelValue ? 'translate-x-[18px] bg-black' : 'translate-x-0'"
      />
    </span>
  </button>
</template>

<script setup lang="ts">
import { computed } from 'vue';

const props = withDefaults(defineProps<{
  modelValue: boolean;
  disabled?: boolean;
  onLabel?: string;
  offLabel?: string;
  ariaLabel?: string;
}>(), {
  disabled: false,
  onLabel: 'On',
  offLabel: 'Off',
  ariaLabel: '',
});

const emit = defineEmits<{
  (e: 'update:modelValue', value: boolean): void;
}>();

const computedAriaLabel = computed(() => {
  if (props.ariaLabel) return props.ariaLabel;
  return props.modelValue ? props.onLabel : props.offLabel;
});

const buttonClasses = computed(() => {
  if (props.disabled) {
    return 'cursor-not-allowed opacity-50';
  }

  return props.modelValue
    ? 'text-ss-text active:scale-[0.98]'
    : 'text-ss-text3 active:scale-[0.98]';
});

const toggle = () => {
  if (props.disabled) return;
  emit('update:modelValue', !props.modelValue);
};
</script>