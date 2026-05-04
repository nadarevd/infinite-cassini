<template>
  <section class="space-y-4">
    <BaseHeader title="ABOUT THIS SEED" />

    <BaseModule>
      <p class="text-sm text-ss-text2">
        “{{ message }}”
      </p>

      <button
        type="button"
        class="mt-5 flex items-center gap-3 text-left transition duration-150 active:scale-[0.98] disabled:cursor-default disabled:active:scale-100"
        :disabled="!authorClickable"
        @click="$emit('authorClick')"
      >
        <div class="flex h-7 w-7 items-center justify-center overflow-hidden rounded-full border border-white/5 bg-white/[0.06] text-sm font-medium uppercase text-ss-text2">
          <img
            v-if="avatarUrl"
            :src="avatarUrl"
            :alt="caption"
            class="h-full w-full object-cover"
          />
          <span v-else>{{ captionInitial }}</span>
        </div>
        <p class="text-sm font-semibold text-ss-text" :class="authorClickable ? 'underline decoration-white/20 underline-offset-4' : ''">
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