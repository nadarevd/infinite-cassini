<template>
  <section class="space-y-3">
    <BaseHeader title="STATS" />

    <BaseModule
      padding="p-0"
      surface-class="bg-meadow-panel"
      border-class="border-meadow-lineStrong"
      corner-accent
    >
      <div class="grid grid-cols-4 divide-x divide-meadow-line">
        <div class="flex min-h-20 flex-col items-center justify-center gap-1.5 px-2.5 py-3 text-center">
          <p class="font-mono text-[9px] uppercase tracking-[0.18em] text-meadow-text3">
            {{ distanceLabel ? 'Range' : 'Pickups' }}
          </p>
          <ion-icon :icon="distanceLabel ? locateOutline : arrowDownCircleOutline" class="text-[18px]" :class="distanceLabel ? 'text-meadow-lush' : 'text-ss-text2'"></ion-icon>
          <p class="font-mono text-[10px] font-medium uppercase tracking-[0.08em]" :class="distanceLabel ? 'text-meadow-lush' : 'text-ss-text'">
            {{ distanceLabel || pickupLabel }}
          </p>
        </div>

        <div class="flex min-h-20 flex-col items-center justify-center gap-1.5 px-2.5 py-3 text-center">
          <p class="font-mono text-[9px] uppercase tracking-[0.18em] text-meadow-text3">Loves</p>
          <ion-icon :icon="heart" class="text-[18px] text-meadow-lushBright"></ion-icon>
          <p class="font-mono text-[10px] font-medium uppercase tracking-[0.08em] text-meadow-lushBright">
            {{ likesLabel }}
          </p>
        </div>

        <div class="flex min-h-20 flex-col items-center justify-center gap-1.5 px-2.5 py-3 text-center">
          <p class="font-mono text-[9px] uppercase tracking-[0.18em] text-meadow-text3">Dropped</p>
          <ion-icon :icon="leafOutline" class="text-[18px] text-ss-text2"></ion-icon>
          <p class="font-mono text-[10px] font-medium uppercase tracking-[0.08em] text-ss-text">
            {{ droppedLabel }}
          </p>
        </div>

        <div class="flex min-h-20 flex-col items-center justify-center gap-1.5 px-2.5 py-3 text-center">
          <p class="font-mono text-[9px] uppercase tracking-[0.18em] text-meadow-text3">Expiry</p>
          <ion-icon :icon="timeOutline" class="text-[18px]" :class="isExpiringSoon ? 'text-red-400' : 'text-ss-text2'"></ion-icon>
          <p class="font-mono text-[10px] font-medium uppercase tracking-[0.08em]" :class="isExpiringSoon ? 'text-red-400' : 'text-ss-text'">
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
import { arrowDownCircleOutline, leafOutline, locateOutline, timeOutline, heart } from 'ionicons/icons';
import BaseHeader from '../base/BaseHeader.vue';
import BaseModule from '../base/BaseModule.vue';

const props = defineProps<{
  pickUps?: number;
  likesCount?: number;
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

const likesLabel = computed(() => {
  const value = props.likesCount || 0;
  if (value >= 1000000) return `${Math.round((value / 1000000) * 10) / 10}M`;
  if (value >= 1000) return `${Math.round((value / 1000) * 10) / 10}K`;
  return `${value}`;
});
</script>