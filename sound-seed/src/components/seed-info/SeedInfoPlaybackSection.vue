<template>
  <section class="space-y-3">
    <BaseHeader title="PLAYBACK" />

    <BaseModule
      padding="p-0"
      surface-class="bg-meadow-canvas"
      border-class="border-meadow-lineStrong"
      overflow-hidden
    >
      <div class="grid grid-cols-[104px_minmax(0,1fr)] gap-3 border-b border-meadow-line bg-[radial-gradient(circle_at_top_left,rgba(225,91,100,0.14),transparent_44%),linear-gradient(180deg,rgba(9,9,9,0.98),rgba(13,13,13,1))] p-3 sm:grid-cols-[116px_minmax(0,1fr)] sm:gap-4 sm:p-4">
        <div class="relative aspect-square overflow-hidden border border-meadow-lineStrong bg-meadow-panel">
          <span class="pointer-events-none absolute inset-[3px] border border-white/[0.05]"></span>
          <img
            v-if="albumArtUrl"
            :src="albumArtUrl"
            :alt="`${trackName} cover art`"
            class="h-full w-full object-cover"
          />
          <div v-else class="flex h-full w-full items-center justify-center font-mono text-[11px] uppercase tracking-[0.18em] text-meadow-text3">
            Seed
          </div>
        </div>

        <div class="min-w-0">
          <div class="flex items-center justify-between gap-2">
            <a
              v-if="externalUrl"
              :href="externalUrl"
              target="_blank"
              rel="noopener noreferrer"
              class="font-mono text-[9px] uppercase tracking-[0.18em] text-meadow-text3 transition-colors duration-150 hover:text-meadow-text"
            >
              Open
            </a>
          </div>

          <div class="mt-4 min-w-0">
            <p class="font-mono text-[9px] uppercase tracking-[0.18em] text-meadow-text3">{{ providerLabel }}</p>
            <h3 class="mt-2 break-words font-mono text-[22px] font-semibold leading-[0.94] tracking-[-0.05em] text-meadow-text">
              {{ trackName }}
            </h3>
            <p class="mt-2 truncate text-[14px] text-meadow-text2">{{ artistName }}</p>
          </div>

        </div>
      </div>

      <div class="border-t border-meadow-line bg-[#090909] p-2.5">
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

const providerLabel = computed(() => {
  if (props.providerId === 'youtube') return 'YouTube Source';
  if (!props.providerId) return 'Playback Source';

  return `${props.providerId.replace(/-/g, ' ')} source`;
});

const embedUrl = computed(() => {
  if (!props.providerTrackId) return '';

  return `/youtube-player.html?videoId=${encodeURIComponent(props.providerTrackId)}`;
});
</script>