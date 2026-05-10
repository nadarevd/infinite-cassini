<template>
  <BaseModule
    padding="p-0"
    surface-class="bg-ss-surface2/95 backdrop-blur-xl"
    border-class="border-ss-hairline shadow-[0_28px_80px_rgba(0,0,0,0.48)]"
    overflow-hidden
  >
    <div class="border-b border-ss-hairline px-4 py-3">
      <div class="flex items-center justify-between gap-3">
        <BaseHeader title="SEARCH RESULTS" />

        <div
          v-if="loading"
          class="flex items-center gap-2 text-[11px] uppercase tracking-[0.18em] text-ss-green"
        >
          <span class="h-2 w-2 animate-pulse rounded-full bg-ss-green" />
          Searching
        </div>

        <div
          v-else-if="tracks.length"
          class="text-[11px] uppercase tracking-[0.18em] text-ss-text3"
        >
          {{ tracks.length }} match{{ tracks.length === 1 ? '' : 'es' }}
        </div>
      </div>

      <p class="mt-2 text-[12px] leading-5 text-ss-text3">
        {{ helperText }}
      </p>
    </div>

    <div class="max-h-[60vh] overflow-y-auto px-2 py-2">
      <div v-if="loading" class="space-y-2 p-2">
        <div
          v-for="index in 4"
          :key="index"
          class="flex animate-pulse items-center gap-3 rounded-ss border border-ss-hairline bg-ss-surface px-3 py-3"
        >
          <div class="h-14 w-14 rounded-ss bg-white/8" />
          <div class="min-w-0 flex-1 space-y-2">
            <div class="h-3.5 w-2/3 rounded bg-white/10" />
            <div class="h-3 w-1/2 rounded bg-white/8" />
            <div class="h-2.5 w-1/3 rounded bg-white/6" />
          </div>
        </div>
      </div>

      <TransitionGroup
        v-else-if="tracks.length"
        name="result-card"
        tag="div"
        class="space-y-2"
      >
        <button
          v-for="track in tracks"
          :key="`${track.provider}:${track.providerTrackId}`"
          type="button"
          class="group flex w-full items-center gap-3 rounded-ss border border-ss-hairline bg-ss-surface px-3 py-3 text-left transition duration-200 hover:border-white/30 hover:bg-white/[0.04] active:scale-[0.99]"
          @click="handleSelect(track)"
        >
          <div class="relative h-16 w-16 flex-none overflow-hidden rounded-ss border border-white/10 bg-black/40">
            <img
              v-if="track.album?.artworkUrl"
              :src="track.album.artworkUrl"
              :alt="track.title"
              class="h-full w-full object-cover transition duration-300 group-hover:scale-[1.03]"
            />
          </div>

          <div class="min-w-0 flex-1">
            <div class="truncate text-[17px] font-semibold leading-tight text-white">
              {{ track.title }}
            </div>
            <div class="mt-1 truncate text-[13px] text-ss-text2">
              {{ track.artists?.[0]?.name }}
            </div>
            <div class="mt-1 truncate text-[11px] uppercase tracking-[0.16em] text-ss-text3">
              {{ track.album?.title || 'Album unavailable' }}
            </div>
          </div>

          <div class="hidden flex-none text-[11px] uppercase tracking-[0.18em] text-ss-text3 sm:block">
            Select
          </div>
        </button>
      </TransitionGroup>

      <div
        v-else
        class="px-4 py-8 text-center text-[13px] leading-6 text-ss-text3"
      >
        {{ emptyText }}
      </div>
    </div>
  </BaseModule>
</template>

<script setup lang="ts">
import { computed } from 'vue';
import BaseHeader from '@/components/base/BaseHeader.vue';
import BaseModule from '@/components/base/BaseModule.vue';
import type { MusicCatalogTrack } from '@/types/music';

const props = defineProps<{
  tracks: MusicCatalogTrack[];
  loading?: boolean;
  query?: string;
  hasSearched?: boolean;
  error?: string | null;
}>();

const emit = defineEmits<{
  (e: 'select', track: MusicCatalogTrack): void;
}>();

const helperText = computed(() => {
  if (props.error) return props.error;
  if (props.loading) return `Searching for "${props.query}".`;
  if (props.tracks.length) return 'Pick a track to open the planting flow.';
  if (props.hasSearched) return `No tracks found for "${props.query}".`;
  return 'Type at least two characters to start searching.';
});

const emptyText = computed(() => {
  if (props.error) return props.error;
  if (props.hasSearched) return 'Nothing matched that search. Try a different title, album, or artist.';
  return 'Search results will appear here with album art, artist, and release details.';
});

const handleSelect = (track: MusicCatalogTrack) => {
  emit('select', track);
};
</script>

<style scoped>
.result-card-enter-active,
.result-card-leave-active {
  transition: all 220ms ease;
}

.result-card-enter-from,
.result-card-leave-to {
  opacity: 0;
  transform: translateY(8px);
}
</style>
