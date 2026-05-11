<template>
  <div class="space-y-4">
    <BaseModule padding="p-4 sm:p-5" surface-class="bg-meadow-canvas" border-class="border-meadow-lineStrong">
      <p class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">Map access</p>
      <p class="mt-3 text-[14px] leading-6 text-meadow-text2">Location keeps the map centered on the real garden around you. If you skip it now, Sound Seed can ask again later when the map needs it.</p>

      <div class="mt-4 border border-meadow-line bg-meadow-panel p-4">
        <p class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">Status</p>
        <p class="mt-2 text-[15px] text-meadow-text">{{ statusLabel }}</p>
        <p v-if="locationLabel" class="mt-2 text-[13px] text-meadow-text2">{{ locationLabel }}</p>
        <p v-if="errorMessage" class="mt-3 text-[13px] leading-5 text-amber-200">{{ errorMessage }}</p>
      </div>
    </BaseModule>

    <BaseModule padding="p-4 sm:p-5" surface-class="bg-meadow-panel2" border-class="border-meadow-line">
      <p class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">Permission request</p>
      <p class="mt-2 text-[13px] leading-5 text-meadow-text2">Granting access here keeps the first map session from dropping users into a cold start with no local context.</p>

      <BaseButton
        class="mt-4"
        type="button"
        disposition="affirmative"
        :loading="requesting"
        @click="$emit('requestLocation')"
      >
        {{ actionLabel }}
      </BaseButton>
    </BaseModule>
  </div>
</template>

<script setup lang="ts">
import { computed } from 'vue';
import BaseButton from '@/components/base/BaseButton.vue';
import BaseModule from '@/components/base/BaseModule.vue';

const props = defineProps<{
  permissionState: 'idle' | 'requesting' | 'granted' | 'fallback';
  locationLabel: string;
  errorMessage: string;
  requesting: boolean;
}>();

defineEmits<{
  (event: 'requestLocation'): void;
}>();

const statusLabel = computed(() => {
  if (props.permissionState === 'granted') return 'Location access granted.';
  if (props.permissionState === 'fallback') return 'Using fallback coordinates for now.';
  if (props.permissionState === 'requesting') return 'Requesting access...';
  return 'Not requested yet.';
});

const actionLabel = computed(() => {
  if (props.permissionState === 'granted') return 'Refresh location';
  if (props.permissionState === 'fallback') return 'Try again';
  return 'Enable location';
});
</script>