<template>
  <section class="space-y-3">
    <BaseHeader title="PLAYBACK" />

    <BaseModule
      padding="p-0"
      surface-class="bg-meadow-canvas"
      border-class="border-meadow-lineStrong"
      overflow-hidden
    >

      <div class="border-t border-meadow-line bg-[#090909]">
        <div class="overflow-hidden border border-meadow-lineStrong bg-black">
          <iframe
            :src="embedUrl"
            title="Track playback"
            class="aspect-video w-full"
            loading="lazy"
            allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture"
            referrerpolicy="strict-origin-when-cross-origin"
            allowfullscreen
          ></iframe>
        </div>
      </div>
    </BaseModule>
  </section>
</template>

<script setup lang="ts">
import { computed } from 'vue';
import type { MusicProviderId } from '@/types/music';
import BaseHeader from '../base/BaseHeader.vue';
import BaseModule from '../base/BaseModule.vue';

const props = defineProps<{
  trackName: string;
  artistName: string;
  albumArtUrl?: string | null;
  providerId?: MusicProviderId | null;
  providerTrackId?: string | null;
  externalUrl?: string | null;
}>();

const embedUrl = computed(() => {
  if (!props.providerTrackId) return '';

  return `/youtube-player.html?videoId=${encodeURIComponent(props.providerTrackId)}`;
});
</script>