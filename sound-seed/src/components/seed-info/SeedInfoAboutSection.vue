<template>
  <section class="space-y-3">
    <BaseHeader title="ABOUT THIS SEED" />

    <BaseModule
      padding="p-3.5 sm:p-4"
      surface-class="bg-meadow-panel"
      border-class="border-meadow-lineStrong"
      corner-accent
    >
      <p class="text-[14px] leading-6 text-ss-text2">
        “{{ message }}”
      </p>

      <button
        type="button"
        class="mt-4 flex items-center gap-2.5 border-t border-meadow-line pt-3 text-left transition duration-150 active:scale-[0.98] disabled:cursor-default disabled:active:scale-100"
        :disabled="!authorClickable"
        @click="$emit('authorClick')"
      >
        <div class="flex h-6 w-6 items-center justify-center overflow-hidden rounded-full border border-meadow-lineStrong bg-meadow-canvas text-[12px] font-medium uppercase text-ss-text2">
          <img
            v-if="avatarUrl"
            :src="avatarUrl"
            :alt="caption"
            class="h-full w-full object-cover"
          />
          <span v-else>{{ captionInitial }}</span>
        </div>
        <p class="text-[13px] font-semibold text-ss-text" :class="authorClickable ? 'underline decoration-white/20 underline-offset-4' : ''">
          {{ caption }}
        </p>
      </button>
    </BaseModule>
  </section>
</template>

<script setup lang="ts">
import { computed } from 'vue';
import BaseHeader from '../base/BaseHeader.vue';
import BaseModule from '../base/BaseModule.vue';

const props = defineProps<{
  message: string;
  caption: string;
  avatarUrl?: string;
  authorClickable?: boolean;
}>();

defineEmits<{
  authorClick: [];
}>();

const captionInitial = computed(() => props.caption.trim().charAt(0) || 'S');
</script>