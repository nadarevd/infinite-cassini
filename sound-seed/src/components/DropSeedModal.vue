<template>
  <ion-content class="drop-seed-content" :fullscreen="true">
    <div class="min-h-full bg-meadow-bg px-3 pb-6 pt-4">
      <div class="flex justify-end">
        <button
          type="button"
          class="flex h-10 w-10 items-center justify-center border border-meadow-line bg-meadow-panel text-meadow-text3 transition hover:border-meadow-lineStrong hover:text-meadow-text active:scale-[0.98]"
          aria-label="Close drop seed modal"
          @click="dismiss"
        >
          <ion-icon :icon="closeOutline" class="text-[18px]" />
        </button>
      </div>

      <div class="mx-auto mt-4 max-w-[720px] space-y-4 pb-4">
        <BaseModule padding="p-0" surface-class="bg-meadow-canvas" border-class="border-meadow-lineStrong" :overflow-hidden="true">
          <div class="flex items-center justify-between border-b border-meadow-line px-4 py-2.5 font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">
            <span>Drop Seed</span>
            <span>Track Loaded</span>
          </div>

          <div class="grid grid-cols-[92px_minmax(0,1fr)] gap-4 px-4 py-4 sm:grid-cols-[108px_minmax(0,1fr)] sm:gap-5 sm:px-5 sm:py-5">
            <div class="h-[92px] w-[92px] flex-none overflow-hidden rounded-ss border border-meadow-line bg-black/40 sm:h-[108px] sm:w-[108px]">
              <img
                v-if="albumArtUrl"
                :src="albumArtUrl"
                :alt="props.track.title"
                class="h-full w-full object-cover"
              />
            </div>

            <div class="min-w-0 flex-1">
              <p class="font-mono text-[11px] uppercase tracking-[0.18em] text-meadow-text3">Selected Track</p>
              <h2 class="mt-2 font-mono text-[22px] font-semibold leading-[0.96] tracking-[-0.05em] text-meadow-text sm:text-[28px]">
                {{ props.track.title }}
              </h2>
              <p class="mt-2 text-[13px] leading-5 text-meadow-text2">
                {{ albumName }}
              </p>

              <div class="mt-4 flex items-center gap-3 border-t border-meadow-line pt-3">
                <div class="flex h-8 w-8 items-center justify-center overflow-hidden rounded-ss border border-meadow-line bg-white/[0.04]">
                  <img
                    v-if="albumArtUrl"
                    :src="albumArtUrl"
                    :alt="artistName"
                    class="h-full w-full object-cover"
                  />
                </div>
                <div class="min-w-0 text-[14px] font-medium text-meadow-text2">
                  {{ artistName }}
                </div>
              </div>
            </div>
          </div>
        </BaseModule>

        <BaseModule padding="p-0" surface-class="bg-meadow-panel" border-class="border-meadow-line" :overflow-hidden="true">
          <div class="flex items-center justify-between border-b border-meadow-line px-4 py-2.5 font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">
            <span>Context Note</span>
            <span>{{ message.length }}/220</span>
          </div>

          <div class="px-4 py-4 sm:px-5 sm:py-4">
            <textarea
              v-model="message"
              placeholder="Why are you planting this here?"
              rows="4"
              maxlength="220"
              class="min-h-[96px] w-full resize-none bg-transparent text-[15px] leading-6 text-meadow-text outline-none placeholder:text-meadow-text3"
            />

            <p class="mt-3 border-t border-meadow-line pt-3 font-mono text-[10px] uppercase tracking-[0.14em] text-meadow-text3">
              Leave context for the next listener.
            </p>
          </div>
        </BaseModule>

        <div class="flex justify-stretch sm:justify-end">
          <BaseButton :full-width="false" disposition="affirmative" size="md" @click="confirmDrop">
            <template #icon>
              <ion-icon :icon="leafOutline" class="text-[16px] text-meadow-lushBright" />
            </template>
            Plant Seed Here
          </BaseButton>
        </div>
      </div>
    </div>
  </ion-content>
</template>

<script setup lang="ts">
import { IonContent, IonIcon, modalController } from '@ionic/vue';
import { computed, ref } from 'vue';
import { closeOutline, leafOutline } from 'ionicons/icons';
import BaseButton from '@/components/base/BaseButton.vue';
import BaseModule from '@/components/base/BaseModule.vue';
import type { MusicCatalogTrack } from '@/types/music';

const props = defineProps<{
  track: MusicCatalogTrack;
}>();

const message = ref('');

const albumArtUrl = computed(() => props.track.album?.artworkUrl || '');
const albumName = computed(() => props.track.album?.title || 'Unknown release');
const artistName = computed(() => props.track.artists?.[0]?.name || 'Unknown artist');

const dismiss = () => modalController.dismiss(undefined, 'cancel');

const confirmDrop = () => {
  modalController.dismiss({ track: props.track, message: message.value }, 'confirm');
};
</script>

<style scoped>
ion-content {
  --background: var(--meadow-bg);
}
</style>
