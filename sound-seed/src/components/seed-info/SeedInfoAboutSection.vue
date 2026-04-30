<template>
  <section class="space-y-4">
    <BaseHeader title="ABOUT THIS SEED" />

    <BaseModule>
      <p class="text-sm text-ss-text2">
        “{{ message }}”
      </p>

      <div class="mt-5 flex items-center gap-3">
        <div class="flex h-7 w-7 items-center justify-center overflow-hidden rounded-full border border-white/5 bg-white/[0.06] text-sm font-medium uppercase text-ss-text2">
          <img
            v-if="avatarUrl"
            :src="avatarUrl"
            :alt="caption"
            class="h-full w-full object-cover"
          />
          <span v-else>{{ captionInitial }}</span>
        </div>
        <p class="text-sm font-semibold text-ss-text">
          {{ caption }}
        </p>
      </div>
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
}>();

const captionInitial = computed(() => props.caption.trim().charAt(0) || 'S');
</script>