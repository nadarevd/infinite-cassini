<template>
  <div class="sticky top-0 z-20 bg-gradient-to-b from-meadow-bg via-meadow-bg to-transparent px-2.5 pb-3 pt-2">
    <div class="flex items-center justify-end gap-2">
      <button
        type="button"
        class="flex h-10 w-10 items-center justify-center border border-meadow-lineStrong bg-meadow-canvas text-meadow-lushBright transition-transform duration-150 active:scale-[0.97] disabled:cursor-not-allowed disabled:opacity-60"
        :aria-label="isOwnSeed ? 'You cannot harvest your own seed' : !canCollect ? 'Move closer to unlock seed' : collected ? 'Seed already collected' : collecting ? 'Collecting seed' : 'Collect seed'"
        :disabled="collecting || collected || !canCollect"
        @click="$emit('collect')"
      >
        <ion-icon :icon="collected ? checkmark : add" class="text-[18px]"></ion-icon>
      </button>

      <button
        type="button"
        class="flex h-10 w-10 items-center justify-center border border-meadow-lush/50 bg-meadow-canvas text-meadow-lush transition-all duration-150 active:scale-[0.97] disabled:cursor-not-allowed disabled:opacity-70"
        :aria-label="isLiked ? 'Unlike this seed' : 'Like this seed'"
        :class="[isLiked ? 'text-meadow-lushBright shadow-[0_0_0_1px_rgba(29,185,84,0.45)_inset]' : 'text-meadow-lush']"
        :disabled="liking"
        @click="$emit('like')"
      >
        <ion-icon :icon="isLiked ? heart : heartOutline" class="text-[18px]"></ion-icon>
      </button>

      <button
        type="button"
        class="flex h-10 w-10 items-center justify-center border border-meadow-line bg-meadow-panel text-meadow-text transition-transform duration-150 active:scale-[0.97]"
        aria-label="Close seed details"
        @click="$emit('dismiss')"
      >
        <ion-icon :icon="close" class="text-[18px]"></ion-icon>
      </button>
    </div>
  </div>
</template>

<script setup lang="ts">
import { IonIcon } from '@ionic/vue';
import { add, checkmark, close, heart, heartOutline } from 'ionicons/icons';

defineProps<{
  collecting: boolean;
  collected: boolean;
  canCollect: boolean;
  isOwnSeed?: boolean;
  isLiked?: boolean;
  liking?: boolean;
}>();

defineEmits<{
  collect: [];
  like: [];
  dismiss: [];
}>();
</script>