<template>
  <section class="space-y-4">
    <BaseHeader title="DETAILS" />

    <BaseModule>
      <div class="flex items-start gap-4">
        <div class="relative h-28 w-28 flex-none overflow-hidden border border-white/5 bg-white/[0.03]">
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
            <span class="relative flex h-12 w-12 items-center justify-center rounded-full border border-white/10 bg-black/70 text-white shadow-[0_12px_24px_rgba(0,0,0,0.3)] backdrop-blur-sm">
              <ion-icon :icon="isPlaying ? pause : play" class="text-[26px]" />
              <span v-if="previewLoading && !previewUrl" class="absolute right-1.5 top-1.5 h-2 w-2 rounded-full bg-white/90 animate-pulse"></span>
            </span>
          </button>
        </div>

        <div class="min-w-0 flex-1">
          <h3 class="break-words text-[25px] font-semibold leading-[0.95] tracking-[-0.09em] text-ss-text">
            {{ trackName }}
          </h3>

          <p
            v-if="releaseName"
            class="mt-2 break-words text-[14px] leading-tight text-ss-text2"
          >
            {{ releaseName }}
          </p>

          <div class="mt-4 flex items-center gap-3">
            <div class="flex h-[30px] w-[30px] items-center justify-center overflow-hidden rounded-full border border-white/5 bg-white/[0.06] text-[12px] font-medium uppercase text-ss-text2">
              <img
                v-if="albumArtUrl"
                :src="albumArtUrl"
                :alt="artistName"
                class="h-full w-full object-cover"
              />
              <span v-else>{{ artistInitial }}</span>
            </div>
            <p class="min-w-0 truncate text-[14px] font-semibold text-ss-text">
              {{ artistName }}
            </p>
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
}>();

const emit = defineEmits<{
  (event: 'request-preview'): void;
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