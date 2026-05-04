<template>
  <section class="space-y-4">
    <BaseHeader title="STATS" />

    <BaseModule padding="p-0">
      <div class="grid grid-cols-3 divide-x divide-ss-hairline">
        <div class="flex min-h-24 flex-col items-center justify-center gap-3 px-3 py-2 text-center">
          <ion-icon :icon="distanceLabel ? locateOutline : heartOutline" class="text-[24px]" :class="distanceLabel ? 'text-ss-green' : 'text-ss-text2'"></ion-icon>
          <p class="text-[11px] font-medium uppercase tracking-[0.08em]" :class="distanceLabel ? 'text-ss-green' : 'text-ss-text'">
            {{ distanceLabel || pickupLabel }}
          </p>
        </div>

        <div class="flex min-h-24 flex-col items-center justify-center gap-3 px-3 py-2 text-center">
          <ion-icon :icon="leafOutline" class="text-[24px] text-ss-text2"></ion-icon>
          <p class="text-[11px] font-medium uppercase tracking-[0.08em] text-ss-text">
            {{ droppedLabel }}
          </p>
        </div>

        <div class="flex min-h-24 flex-col items-center justify-center gap-3 px-3 py-2 text-center">
          <ion-icon :icon="timeOutline" class="text-[24px]" :class="isExpiringSoon ? 'text-red-400' : 'text-ss-text2'"></ion-icon>
          <p class="text-[11px] font-medium uppercase tracking-[0.08em]" :class="isExpiringSoon ? 'text-red-400' : 'text-ss-text'">
            {{ expiryLabel }}
          </p>
        </div>
      </div>
    </BaseModule>
  </section>
</template>

<script setup lang="ts">
import { computed } from 'vue';
import { IonIcon } from '@ionic/vue';
import { heartOutline, leafOutline, locateOutline, timeOutline } from 'ionicons/icons';
import BaseHeader from '../base/BaseHeader.vue';
import BaseModule from '../base/BaseModule.vue';

const props = defineProps<{
  pickUps?: number;
  distanceLabel?: string | null;
  droppedLabel: string;
  expiryLabel: string;
  isExpiringSoon: boolean;
}>();

const pickupLabel = computed(() => {
  const value = props.pickUps || 0;
  if (value >= 1000000) return `${Math.round((value / 1000000) * 10) / 10}M`;
  if (value >= 1000) return `${Math.round((value / 1000) * 10) / 10}K`;
  return `${value}`;
});
</script>