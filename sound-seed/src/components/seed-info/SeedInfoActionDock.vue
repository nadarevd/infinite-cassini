<template>
  <div class="sticky top-0 z-20 bg-gradient-to-b from-ss-bg via-ss-bg to-transparent px-6 pb-6 pt-4">
    <div class="flex items-center justify-end gap-3">
      <button
        type="button"
        class="flex h-11 w-11 items-center justify-center rounded-full border border-black/15 bg-ss-green text-black transition-transform duration-150 active:scale-[0.96] disabled:cursor-not-allowed disabled:opacity-60"
        :aria-label="isOwnSeed ? 'You cannot harvest your own seed' : !canCollect ? 'Move closer to unlock seed' : collected ? 'Seed already collected' : collecting ? 'Collecting seed' : 'Collect seed'"
        :disabled="collecting || collected || !canCollect"
        @click="$emit('collect')"
      >
        <ion-icon :icon="collected ? checkmark : add" class="text-[20px]"></ion-icon>
      </button>

      <button
        type="button"
        class="flex h-11 w-11 items-center justify-center rounded-full border border-white/5 bg-white/[0.07] text-ss-text transition-transform duration-150 active:scale-[0.96] disabled:cursor-not-allowed disabled:opacity-45"
        aria-label="Jump to listening links"
        :disabled="!canJumpToLinks"
        @click="$emit('jumpToLinks')"
      >
        <ion-icon :icon="ellipsisHorizontal" class="text-[20px]"></ion-icon>
      </button>

      <button
        type="button"
        class="flex h-11 w-11 items-center justify-center rounded-full border border-white/5 bg-white/[0.07] text-ss-text transition-transform duration-150 active:scale-[0.96]"
        aria-label="Close seed details"
        @click="$emit('dismiss')"
      >
        <ion-icon :icon="close" class="text-[20px]"></ion-icon>
      </button>
    </div>
  </div>
</template>

<script setup lang="ts">
import { IonIcon } from '@ionic/vue';
import { add, checkmark, close, ellipsisHorizontal } from 'ionicons/icons';

defineProps<{
  collecting: boolean;
  collected: boolean;
  canCollect: boolean;
  canJumpToLinks: boolean;
  isOwnSeed?: boolean;
}>();

defineEmits<{
  collect: [];
  jumpToLinks: [];
  dismiss: [];
}>();
</script>