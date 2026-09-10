<template>
  <Transition name="overlay-fade">
    <div
      v-if="isOpen"
      class="fixed inset-0 z-[3000] overflow-y-auto bg-black/80 px-4 pb-[calc(1.25rem+env(safe-area-inset-bottom))] pt-[calc(1rem+env(safe-area-inset-top))] backdrop-blur-sm"
    >
      <div class="flex justify-end">
        <button
          type="button"
          class="flex h-12 w-12 items-center justify-center rounded-full bg-white/[0.06] text-white transition hover:bg-white/[0.1] active:scale-[0.97]"
          aria-label="Close confirmation overlay"
          @click="$emit('close')"
        >
          <ion-icon :icon="closeOutline" class="text-[28px]" />
        </button>
      </div>

      <div class="mx-auto flex min-h-[calc(100%-3.25rem)] w-full max-w-[760px] flex-col justify-center gap-4">
        <BaseModule padding="p-0" surface-class="bg-ss-surface" border-class="border-ss-hairline">
          <div class="px-4 py-8 sm:px-8 sm:py-10">
            <div class="mx-auto flex max-w-md flex-col items-center text-center">
              <div class="h-40 w-40 overflow-hidden rounded-ss border border-white/10 bg-black/40 sm:h-44 sm:w-44">
                <img
                  v-if="albumArtUrl"
                  :src="albumArtUrl"
                  :alt="track?.title || 'Dropped track'"
                  class="h-full w-full object-cover"
                />
              </div>

              <div class="mt-5 flex items-center gap-3">
                <div class="h-10 w-10 overflow-hidden rounded-full border border-white/10 bg-white/5">
                  <img
                    v-if="albumArtUrl"
                    :src="albumArtUrl"
                    :alt="artistName"
                    class="h-full w-full object-cover"
                  />
                </div>
                <div class="text-[22px] font-semibold text-white">
                  {{ artistName }}
                </div>
              </div>

              <div class="mt-8 flex items-center justify-center gap-4">
                <div class="flex h-12 w-12 items-center justify-center rounded-full bg-ss-green text-black">
                  <ion-icon :icon="checkmarkOutline" class="text-[28px]" />
                </div>
                <div class="text-[30px] font-semibold uppercase leading-none tracking-[0.12em] text-white">
                  Seed Dropped
                </div>
              </div>

              <p class="mt-5 max-w-[30rem] text-[16px] leading-8 text-ss-text3 sm:text-[18px]">
                {{ track?.title || 'Your track' }} has been planted here, thanks for contributing to the community.
              </p>
            </div>
          </div>
        </BaseModule>

        <BaseButton size="md" @click="$emit('close')">
          Back to Map
        </BaseButton>
      </div>
    </div>
  </Transition>
</template>

<script setup lang="ts">
import { computed } from 'vue';
import { IonIcon } from '@ionic/vue';
import { checkmarkOutline, closeOutline, leafOutline } from 'ionicons/icons';
import BaseButton from '@/components/base/BaseButton.vue';
import BaseModule from '@/components/base/BaseModule.vue';
import type { MusicCatalogTrack } from '@/types/music';

const props = defineProps<{
  isOpen: boolean;
  track?: MusicCatalogTrack | null;
}>();

defineEmits<{
  (e: 'close'): void;
  (e: 'plant-another'): void;
}>();

const albumArtUrl = computed(() => props.track?.album?.artworkUrl || '');
const artistName = computed(() => props.track?.artists?.[0]?.name || 'Unknown artist');
</script>

<style scoped>
.overlay-fade-enter-active,
.overlay-fade-leave-active {
  transition: opacity 220ms ease;
}

.overlay-fade-enter-from,
.overlay-fade-leave-to {
  opacity: 0;
}
</style>