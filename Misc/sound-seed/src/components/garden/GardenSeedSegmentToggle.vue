<template>
  <BaseModule padding="p-0" overflow-hidden>
    <div class="grid grid-cols-2 divide-x divide-ss-hairline">
      <button
        type="button"
        class="h-10 text-[13px] font-semibold tracking-[0.02em] transition"
        :class="modelValue === 'collected' ? 'bg-white text-black' : 'bg-ss-surface1 text-white hover:bg-white/[0.05]'"
        @click="update('collected')"
      >
        Picked up
      </button>
      <button
        type="button"
        class="h-10 text-[13px] font-semibold tracking-[0.02em] transition"
        :class="modelValue === 'dropped' ? 'bg-white text-black' : 'bg-ss-surface1 text-white hover:bg-white/[0.05]'"
        @click="update('dropped')"
      >
        Placed by You
      </button>
    </div>
  </BaseModule>
</template>

<script setup lang="ts">
import BaseModule from '@/components/base/BaseModule.vue';

defineProps<{
  modelValue: 'collected' | 'dropped';
}>();

const emit = defineEmits<{
  (e: 'update:modelValue', value: 'collected' | 'dropped'): void;
}>();

const update = (value: 'collected' | 'dropped') => {
  emit('update:modelValue', value);
};
</script>
