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
          v-else-if="albums.length"
          class="text-[11px] uppercase tracking-[0.18em] text-ss-text3"
        >
          {{ albums.length }} match{{ albums.length === 1 ? '' : 'es' }}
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
        v-else-if="albums.length"
        tag="div"
        class="space-y-2"
        enter-active-class="transition-all duration-200 ease-out"
        leave-active-class="transition-all duration-200 ease-in"
        enter-from-class="translate-y-2 opacity-0"
        leave-to-class="translate-y-2 opacity-0"
      >
        <button
          v-for="album in albums"
          :key="album.id"
          type="button"
          class="group flex w-full items-center gap-3 rounded-ss border border-ss-hairline bg-ss-surface px-3 py-3 text-left transition duration-200 hover:border-white/30 hover:bg-white/[0.04] active:scale-[0.99]"
          @click="handleSelect(album)"
        >
          <div class="relative h-16 w-16 flex-none overflow-hidden rounded-ss border border-white/10 bg-black/40">
            <img
              v-if="album.images?.[0]?.url"
              :src="album.images[0].url"
              :alt="album.name"
              class="h-full w-full object-cover transition duration-300 group-hover:scale-[1.03]"
            />
            <div
              v-else
              class="flex h-full w-full items-center justify-center bg-white/[0.04] text-[18px] font-semibold uppercase tracking-[0.08em] text-white"
            >
              {{ album.name.slice(0, 2) }}
            </div>
          </div>

          <div class="min-w-0 flex-1">
            <div class="truncate text-[17px] font-semibold leading-tight text-white">
              {{ album.name }}
            </div>
            <div class="mt-1 truncate text-[13px] text-ss-text2">
              {{ artistNames(album) }}
            </div>
            <div class="mt-1 truncate text-[11px] uppercase tracking-[0.16em] text-ss-text3">
              {{ album.release_date?.slice(0, 4) || 'Release unknown' }}
            </div>
          </div>

          <div class="hidden flex-none text-[11px] uppercase tracking-[0.18em] text-ss-text3 sm:block">
            Add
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

const props = defineProps<{
  albums: any[];
  loading?: boolean;
  query?: string;
  hasSearched?: boolean;
  error?: string | null;
}>();

const emit = defineEmits<{
  (e: 'select', album: any): void;
}>();

const helperText = computed(() => {
  if (props.error) return props.error;
  if (props.loading) return `Searching Spotify albums for "${props.query}".`;
  if (props.albums.length) return 'Pick an album to add it to the public profile.';
  if (props.hasSearched) return `No albums found for "${props.query}".`;
  return 'Type at least two characters to start searching.';
});

const emptyText = computed(() => {
  if (props.error) return props.error;
  if (props.hasSearched) return 'Nothing matched that search. Try a different album or artist.';
  return 'Search results will appear here with album art, artist, and release details.';
});

const artistNames = (album: any) => album.artists?.map((artist: any) => artist.name).join(', ') || 'Unknown artist';

const handleSelect = (album: any) => {
  emit('select', album);
};
</script>