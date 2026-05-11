<template>
  <section class="space-y-3">
    <BaseHeader title="DETAILS" />

    <BaseModule
      padding="p-3.5 sm:p-4"
      surface-class="bg-meadow-canvas"
      border-class="border-meadow-lineStrong"
      corner-accent
    >
      <div class="flex items-start gap-3.5">
        <div class="relative h-24 w-24 flex-none overflow-hidden border border-meadow-lineStrong bg-meadow-panel sm:h-28 sm:w-28">
          <span class="pointer-events-none absolute inset-[3px] border border-white/[0.05]"></span>
          <img
            v-if="albumArtUrl"
            :src="albumArtUrl"
            :alt="`${trackName} cover art`"
            class="h-full w-full object-cover"
          />

          <button
            v-if="showPreviewButton"
            type="button"
            class="absolute inset-0 flex items-center justify-center bg-black/20 transition duration-150 hover:bg-black/35 disabled:cursor-default disabled:bg-black/10"
            :aria-label="isPlaying ? 'Pause sample preview' : 'Play sample preview'"
            @click="togglePreview"
          >
            <span class="relative flex h-10 w-10 items-center justify-center rounded-full border border-white/10 bg-black/70 text-white shadow-[0_12px_24px_rgba(0,0,0,0.3)] backdrop-blur-sm">
              <ion-icon :icon="isPlaying ? pause : play" class="text-[22px]" />
              <span v-if="previewLoading && !previewUrl" class="absolute right-1.5 top-1.5 h-2 w-2 rounded-full bg-white/90 animate-pulse"></span>
            </span>
          </button>
        </div>

        <div class="min-w-0 flex-1">
          <h3 class="break-words text-[22px] font-semibold leading-[0.96] tracking-[-0.07em] text-ss-text sm:text-[24px]">
            {{ trackName }}
          </h3>

          <p
            v-if="releaseName"
            class="mt-1.5 break-words text-[13px] leading-5 text-ss-text2"
          >
            {{ releaseName }}
          </p>

          <div class="mt-4 border-t border-meadow-line pt-3">
            <p class="font-mono text-[9px] uppercase tracking-[0.18em] text-meadow-text3">Artist</p>
            <button
              type="button"
              class="mt-2 flex w-full items-center gap-2.5 text-left transition-opacity duration-150"
              :class="artistClickable ? 'hover:opacity-90 active:opacity-80' : 'cursor-default'"
              :disabled="!artistClickable"
              @click="$emit('artist-click')"
            >
              <div class="flex h-[30px] w-[30px] items-center justify-center overflow-hidden rounded-full border border-meadow-lineStrong bg-meadow-panel text-[12px] font-medium uppercase text-ss-text2">
                <img
                  v-if="albumArtUrl"
                  :src="albumArtUrl"
                  :alt="artistName"
                  class="h-full w-full object-cover"
                />
                <span v-else>{{ artistInitial }}</span>
              </div>
              <p class="min-w-0 truncate text-[13px] font-semibold text-ss-text" :class="artistClickable ? 'underline decoration-white/20 underline-offset-4' : ''">
                {{ artistName }}
              </p>
            </button>
          </div>
        </div>
      </div>
    </BaseModule>
  </section>
</template>

<script setup lang="ts">
import { IonIcon } from '@ionic/vue';
import { pause, play } from 'ionicons/icons';
import { computed, onBeforeUnmount, ref, watch } from 'vue';
import BaseHeader from '../base/BaseHeader.vue';
import BaseModule from '../base/BaseModule.vue';

const props = defineProps<{
  trackName: string;
  artistName: string;
  albumArtUrl?: string;
  releaseName?: string | null;
  previewUrl?: string | null;
  previewLoading?: boolean;
  canRequestPreview?: boolean;
  artistClickable?: boolean;
}>();

const emit = defineEmits<{
  (event: 'request-preview'): void;
  (event: 'artist-click'): void;
}>();

const artistInitial = computed(() => props.artistName.trim().charAt(0) || '?');
const isPlaying = ref(false);
let audio: HTMLAudioElement | null = null;

const showPreviewButton = computed(() => Boolean(props.previewUrl || props.canRequestPreview || props.previewLoading));

const stopPreview = () => {
  if (!audio) {
    isPlaying.value = false;
    return;
  }

  audio.pause();
  audio.currentTime = 0;
  audio.onended = null;
  audio = null;
  isPlaying.value = false;
};

const togglePreview = async () => {
  if (props.previewLoading) return;

  if (!props.previewUrl) {
    emit('request-preview');
    return;
  }

  if (!audio || audio.src !== props.previewUrl) {
    stopPreview();
    audio = new Audio(props.previewUrl);
    audio.onended = () => {
      if (audio) {
        audio.currentTime = 0;
      }

      isPlaying.value = false;
    };
  }

  if (audio.paused) {
    try {
      await audio.play();
      isPlaying.value = true;
    } catch {
      isPlaying.value = false;
    }

    return;
  }

  stopPreview();
};

watch(() => props.previewUrl, () => {
  stopPreview();
});

onBeforeUnmount(() => {
  stopPreview();
});
</script>