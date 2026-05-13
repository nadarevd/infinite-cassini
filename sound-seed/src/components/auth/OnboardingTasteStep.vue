<template>
  <div class="space-y-4">
    <BaseModule padding="p-4 sm:p-5" surface-class="bg-meadow-canvas" border-class="border-meadow-lineStrong">
      <div>
        <BaseHeader title="Favorite genres" />
        <p class="mt-1 text-[13px] text-meadow-text2">Pick a few anchors for the kinds of seeds you want to find first.</p>
      </div>

      <div class="mt-4 grid grid-cols-2 gap-2 sm:grid-cols-4">
        <button
          v-for="genre in genreOptions"
          :key="genre"
          type="button"
          class="min-h-[52px] border px-3 text-left text-[13px] transition"
          :class="favoriteGenres.includes(genre)
            ? 'border-meadow-lineStrong bg-meadow-text text-meadow-bg'
            : 'border-meadow-line bg-meadow-panel text-meadow-text2 hover:border-meadow-lineStrong hover:text-meadow-text'"
          @click="$emit('toggleGenre', genre)"
        >
          {{ genre }}
        </button>
      </div>
    </BaseModule>

    <BaseModule padding="p-4 sm:p-5" surface-class="bg-meadow-panel2" border-class="border-meadow-line">
      <div>
        <BaseHeader title="Discovery modes" />
        <p class="mt-1 text-[13px] text-meadow-text2">This tunes what kind of planting and pickup patterns should feel relevant.</p>
      </div>

      <div class="mt-4 grid gap-2 sm:grid-cols-2">
        <button
          v-for="mode in discoveryOptions"
          :key="mode"
          type="button"
          class="min-h-[56px] border px-3 text-left text-[13px] transition"
          :class="discoveryModes.includes(mode)
            ? 'border-meadow-lineStrong bg-meadow-text text-meadow-bg'
            : 'border-meadow-line bg-meadow-panel text-meadow-text2 hover:border-meadow-lineStrong hover:text-meadow-text'"
          @click="$emit('toggleDiscoveryMode', mode)"
        >
          {{ mode }}
        </button>
      </div>
    </BaseModule>

    <BaseModule padding="p-4 sm:p-5" surface-class="bg-meadow-canvas" border-class="border-meadow-lineStrong">
      <BaseHeader title="Signal calibration" />

      <div class="mt-4 grid gap-4 sm:grid-cols-2">
        <div>
          <span class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">Energy</span>
          <div class="mt-2 grid grid-cols-2 gap-2">
            <button
              v-for="option in energyOptions"
              :key="option"
              type="button"
              class="h-11 border px-3 text-[12px] uppercase tracking-[0.12em] transition"
              :class="energyLevel === option
                ? 'border-meadow-lineStrong bg-meadow-text text-meadow-bg'
                : 'border-meadow-line bg-meadow-panel text-meadow-text2 hover:border-meadow-lineStrong hover:text-meadow-text'"
              @click="$emit('update:energyLevel', energyLevel === option ? null : option)"
            >
              {{ option }}
            </button>
          </div>
        </div>

        <div>
          <span class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">Favorite decade</span>
          <div class="mt-2 grid grid-cols-3 gap-2">
            <button
              v-for="option in decadeOptions"
              :key="option"
              type="button"
              class="h-11 border px-3 text-[12px] uppercase tracking-[0.12em] transition"
              :class="favoriteDecade === option
                ? 'border-meadow-lineStrong bg-meadow-text text-meadow-bg'
                : 'border-meadow-line bg-meadow-panel text-meadow-text2 hover:border-meadow-lineStrong hover:text-meadow-text'"
              @click="$emit('update:favoriteDecade', favoriteDecade === option ? null : option)"
            >
              {{ option }}
            </button>
          </div>
        </div>
      </div>

      <!-- Favorite artists search -->
      <div class="mt-4">
        <span class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">Favorite artists</span>

        <!-- Selected chips -->
        <div v-if="favoriteArtists.length > 0" class="mt-2 flex flex-wrap gap-2">
          <button
            v-for="name in favoriteArtists"
            :key="name"
            type="button"
            class="flex items-center gap-1.5 border border-meadow-lush bg-meadow-lush/12 px-2.5 py-1 text-[12px] text-meadow-text transition hover:bg-meadow-lush/20"
            @click="removeArtist(name)"
          >
            {{ name }}
            <span class="text-meadow-text3">✕</span>
          </button>
        </div>

        <!-- Search input -->
        <div class="relative mt-2">
          <input
            v-model="artistQuery"
            class="h-12 w-full border border-meadow-line bg-meadow-panel px-3 text-[14px] text-meadow-text outline-none transition focus:border-meadow-lineStrong"
            type="text"
            placeholder="Search for an artist…"
            autocomplete="off"
          />
          <div v-if="isSearching || isLoadingDefaults" class="absolute right-3 top-1/2 -translate-y-1/2">
            <div class="h-4 w-4 animate-spin rounded-full border-2 border-meadow-text3 border-t-transparent"></div>
          </div>
        </div>

        <!-- Results grid 3×N -->
        <div v-if="visibleResults.length > 0" class="mt-3 grid grid-cols-3 gap-3">
          <button
            v-for="artist in visibleResults"
            :key="artist.name"
            type="button"
            class="flex flex-col items-center gap-2 rounded-none p-2 transition hover:bg-meadow-panel"
            @click="toggleArtist(artist.name)"
          >
            <div
              class="relative h-16 w-16 overflow-hidden rounded-full bg-meadow-panel2 transition"
              :class="favoriteArtists.includes(artist.name)
                ? 'ring-2 ring-meadow-lushBright ring-offset-2 ring-offset-meadow-canvas'
                : 'border border-meadow-lineStrong'"
            >
              <img
                v-if="artist.imageUrl"
                :src="artist.imageUrl"
                :alt="artist.name"
                class="h-full w-full object-cover"
                referrerpolicy="no-referrer"
                loading="eager"
              />
              <div v-else class="flex h-full w-full items-center justify-center font-mono text-[18px] font-semibold uppercase text-meadow-text3">
                {{ artist.name[0] }}
              </div>
              <!-- Selected overlay -->
              <div
                v-if="favoriteArtists.includes(artist.name)"
                class="absolute inset-0 flex items-center justify-center rounded-full bg-meadow-lush/50"
              >
                <svg class="h-7 w-7 drop-shadow" fill="none" stroke="white" stroke-width="3" viewBox="0 0 24 24"><path stroke-linecap="round" stroke-linejoin="round" d="M5 13l4 4L19 7" /></svg>
              </div>
            </div>
            <span
              class="line-clamp-2 text-center text-[11px] leading-4 transition"
              :class="favoriteArtists.includes(artist.name) ? 'text-meadow-lushBright font-medium' : 'text-meadow-text2'"
            >{{ artist.name }}</span>
          </button>
        </div>

        <p v-else-if="artistQuery.length > 1 && !isSearching" class="mt-3 text-[13px] text-meadow-text3">No results found.</p>
      </div>
    </BaseModule>
  </div>
</template>

<script setup lang="ts">
import { onMounted, ref, watch } from 'vue';
import BaseHeader from '@/components/base/BaseHeader.vue';
import BaseModule from '@/components/base/BaseModule.vue';
import { musicCatalogProvider } from '@/services/musicCatalog';

interface ArtistResult {
  name: string;
  imageUrl: string | null;
}

const props = defineProps<{
  favoriteGenres: string[];
  discoveryModes: string[];
  favoriteArtists: string[];
  energyLevel: string | null;
  favoriteDecade: string | null;
}>();

const emit = defineEmits<{
  (event: 'toggleGenre', value: string): void;
  (event: 'toggleDiscoveryMode', value: string): void;
  (event: 'update:favoriteArtists', value: string[]): void;
  (event: 'update:energyLevel', value: string | null): void;
  (event: 'update:favoriteDecade', value: string | null): void;
}>();

const genreOptions = ['Hip-Hop', 'R&B', 'Pop', 'House', 'Afrobeats', 'Jazz', 'Indie', 'Ambient'];
const discoveryOptions = ['Hidden gems', 'Late-night mood', 'Local scenes', 'Club energy', 'Lyrics first', 'Instrumental texture'];
const energyOptions = ['low', 'medium', 'high', 'Any'];
const decadeOptions = ['70s', '80s', '90s', '2000s', '2010s', '2020s', 'Any'];

// --- Artist search ---
const artistQuery = ref('');
const artistResults = ref<ArtistResult[]>([]);
const defaultResults = ref<ArtistResult[]>([]);
const isSearching = ref(false);
const isLoadingDefaults = ref(false);
let searchTimer: ReturnType<typeof setTimeout> | null = null;

// Shown grid: default grid when no query, search results otherwise
const visibleResults = ref<ArtistResult[]>([]);

async function fetchArtistsFromQuery(query: string): Promise<ArtistResult[]> {
  const tracks = await musicCatalogProvider.searchTracks(query);
  const seen = new Set<string>();
  const results: ArtistResult[] = [];
  for (const track of tracks) {
    for (const artist of track.artists) {
      const key = artist.name.toLowerCase();
      if (!seen.has(key)) {
        seen.add(key);
        results.push({ name: artist.name, imageUrl: track.album?.artworkUrl ?? null });
      }
      if (results.length >= 9) break;
    }
    if (results.length >= 9) break;
  }
  return results;
}

watch(artistQuery, (query) => {
  if (searchTimer) clearTimeout(searchTimer);
  artistResults.value = [];

  if (query.trim().length < 2) {
    visibleResults.value = defaultResults.value;
    return;
  }

  searchTimer = setTimeout(async () => {
    isSearching.value = true;
    try {
      artistResults.value = await fetchArtistsFromQuery(query.trim());
      visibleResults.value = artistResults.value;
    } catch {
      artistResults.value = [];
      visibleResults.value = [];
    } finally {
      isSearching.value = false;
    }
  }, 450);
});

onMounted(async () => {
  isLoadingDefaults.value = true;
  try {
    defaultResults.value = await fetchArtistsFromQuery('top hits 2025');
    if (artistQuery.value.trim().length < 2) {
      visibleResults.value = defaultResults.value;
    }
  } catch {
    defaultResults.value = [];
  } finally {
    isLoadingDefaults.value = false;
  }
});

function toggleArtist(name: string) {
  const current = [...props.favoriteArtists];
  const idx = current.indexOf(name);
  if (idx === -1) {
    current.push(name);
  } else {
    current.splice(idx, 1);
  }
  emit('update:favoriteArtists', current);
}

function removeArtist(name: string) {
  emit('update:favoriteArtists', props.favoriteArtists.filter(a => a !== name));
}
</script>