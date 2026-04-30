<template>
  <BaseModule padding="p-0" overflow-hidden>
    <div v-if="isLoading" class="px-4 py-8 text-center text-ss-text3">Loading seeds…</div>
    <div v-else-if="seeds.length === 0" class="px-4 py-8 text-center text-ss-text3">
      {{ emptyLabel }}
    </div>
    <button
      v-for="seed in seeds"
      :key="`${seed.id}-${seed.is_collected ? 'c' : 'd'}`"
      type="button"
      class="flex w-full items-center gap-3 border-b border-ss-hairline px-0 py-0 text-left transition last:border-b-0 hover:bg-white/[0.03]"
      @click="emit('select', seed)"
    >
      <img :src="seed.album_art_url" :alt="seed.track_name" class="h-20 w-20 flex-none object-cover" />
      <div class="min-w-0 flex-1 py-3">
        <div class="truncate text-[16px] leading-tight text-white">{{ seed.track_name }}</div>
        <div class="mt-1 truncate text-[16px] text-ss-text2">{{ seed.artist_name }}</div>
      </div>
      <div class="pr-3 text-right">
        <div class="text-[11px] text-ss-text2">{{ getTimeLabel(seed) }}</div>
        <ion-icon :icon="chevronForward" class="mt-1 text-[16px] text-ss-text3" />
      </div>
    </button>
  </BaseModule>
</template>

<script setup lang="ts">
import { IonIcon } from '@ionic/vue';
import { chevronForward } from 'ionicons/icons';
import BaseModule from '@/components/base/BaseModule.vue';
import type { Seed } from '@/stores/seeds';

defineProps<{
  seeds: Seed[];
  isLoading: boolean;
  emptyLabel: string;
  getTimeLabel: (seed: Seed) => string;
}>();

const emit = defineEmits<{
  (e: 'select', seed: Seed): void;
}>();
</script>
