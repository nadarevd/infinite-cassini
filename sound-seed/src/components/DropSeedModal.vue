<template>
  <ion-content class="drop-seed-content" :fullscreen="true">
    <div class="min-h-full bg-ss-bg px-3 pb-10 pt-6">
      <div class="flex justify-end">
        <button
          type="button"
          class="flex h-11 w-11 items-center justify-center rounded-full bg-white/[0.06] text-white transition hover:bg-white/[0.1] active:scale-[0.97]"
          aria-label="Close drop seed modal"
          @click="dismiss"
        >
          <ion-icon :icon="closeOutline" class="text-[24px]" />
        </button>
      </div>

      <div class="mx-auto mt-5 max-w-[720px] space-y-8 pb-6">
        <section class="space-y-4">
          <BaseHeader title="DETAILS" />
          <BaseModule padding="p-4 sm:p-5" surface-class="bg-ss-surface" border-class="border-ss-hairline">
            <div class="flex items-center gap-4">
              <div class="h-28 w-28 flex-none overflow-hidden rounded-ss border border-white/10 bg-black/40 sm:h-32 sm:w-32">
                <img
                  v-if="albumArtUrl"
                  :src="albumArtUrl"
                  :alt="props.track.title"
                  class="h-full w-full object-cover"
                />
              </div>

              <div class="min-w-0 flex-1">
                <h2 class="text-[28px] font-semibold leading-[1.02] tracking-[0.02em] text-white">
                  {{ props.track.title }}
                </h2>
                <p class="mt-1 text-[14px] text-ss-text2">
                  {{ albumName }}
                </p>

                <div class="mt-5 flex items-center gap-3">
                  <div class="h-9 w-9 overflow-hidden rounded-full border border-white/10 bg-white/5">
                    <img
                      v-if="albumArtUrl"
                      :src="albumArtUrl"
                      :alt="artistName"
                      class="h-full w-full object-cover"
                    />
                  </div>
                  <div class="min-w-0 text-[15px] font-medium text-white">
                    {{ artistName }}
                  </div>
                </div>
              </div>
            </div>
          </BaseModule>
        </section>

        <section class="space-y-4">
          <BaseHeader title="ABOUT THIS SEED" />
          <BaseModule padding="p-4 sm:p-5" surface-class="bg-ss-surface" border-class="border-ss-hairline">
            <textarea
              v-model="message"
              placeholder="Why are you planting this here?"
              rows="5"
              maxlength="220"
              class="min-h-[132px] w-full resize-none bg-transparent text-[18px] leading-8 text-white outline-none placeholder:text-ss-text3"
            />

            <div class="mt-4 flex items-center justify-between gap-3 text-[11px] uppercase tracking-[0.18em] text-ss-text3">
              <span>Leave context for the next listener.</span>
              <span>{{ message.length }}/220</span>
            </div>
          </BaseModule>
        </section>

        <BaseButton disposition="affirmative" size="md" @click="confirmDrop">
          <template #icon>
            <ion-icon :icon="leafOutline" class="text-[24px]" />
          </template>
          Plant Seed Here
        </BaseButton>
      </div>
    </div>
  </ion-content>
</template>

<script setup lang="ts">
import { IonContent, IonIcon, modalController } from '@ionic/vue';
import { computed, ref } from 'vue';
import { closeOutline, leafOutline } from 'ionicons/icons';
import BaseButton from '@/components/base/BaseButton.vue';
import BaseHeader from '@/components/base/BaseHeader.vue';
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
  --background: var(--ss-bg);
}
</style>
