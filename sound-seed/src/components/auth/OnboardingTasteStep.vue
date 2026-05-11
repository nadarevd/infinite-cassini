<template>
  <div class="space-y-4">
    <BaseModule padding="p-4 sm:p-5" surface-class="bg-meadow-canvas" border-class="border-meadow-lineStrong">
      <div class="flex items-center justify-between gap-3">
        <div>
          <p class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">Favorite genres</p>
          <p class="mt-1 text-[13px] text-meadow-text2">Pick a few anchors for the kinds of seeds you want to find first.</p>
        </div>
        <span class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">{{ favoriteGenres.length }} selected</span>
      </div>

      <div class="mt-4 grid grid-cols-2 gap-2 sm:grid-cols-4">
        <button
          v-for="genre in genreOptions"
          :key="genre"
          type="button"
          class="min-h-[52px] border px-3 text-left text-[13px] transition"
          :class="favoriteGenres.includes(genre)
            ? 'border-meadow-lush bg-meadow-lush/12 text-meadow-text shadow-[0_0_0_1px_rgba(0,201,150,0.14)_inset]'
            : 'border-meadow-line bg-meadow-panel text-meadow-text2 hover:border-meadow-lineStrong hover:text-meadow-text'"
          @click="$emit('toggleGenre', genre)"
        >
          {{ genre }}
        </button>
      </div>
    </BaseModule>

    <BaseModule padding="p-4 sm:p-5" surface-class="bg-meadow-panel2" border-class="border-meadow-line">
      <div class="flex items-center justify-between gap-3">
        <div>
          <p class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">Discovery modes</p>
          <p class="mt-1 text-[13px] text-meadow-text2">This tunes what kind of planting and pickup patterns should feel relevant.</p>
        </div>
        <span class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">{{ discoveryModes.length }} selected</span>
      </div>

      <div class="mt-4 grid gap-2 sm:grid-cols-2">
        <button
          v-for="mode in discoveryOptions"
          :key="mode"
          type="button"
          class="min-h-[56px] border px-3 text-left text-[13px] transition"
          :class="discoveryModes.includes(mode)
            ? 'border-meadow-lush bg-meadow-lush/12 text-meadow-text shadow-[0_0_0_1px_rgba(0,201,150,0.14)_inset]'
            : 'border-meadow-line bg-meadow-panel text-meadow-text2 hover:border-meadow-lineStrong hover:text-meadow-text'"
          @click="$emit('toggleDiscoveryMode', mode)"
        >
          {{ mode }}
        </button>
      </div>
    </BaseModule>

    <BaseModule padding="p-4 sm:p-5" surface-class="bg-meadow-canvas" border-class="border-meadow-lineStrong">
      <p class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">Signal calibration</p>

      <div class="mt-4 grid gap-4 sm:grid-cols-2">
        <div>
          <p class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">Energy</p>
          <div class="mt-2 grid grid-cols-3 gap-2">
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
          <p class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">Favorite decade</p>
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

      <div class="mt-4 space-y-4">
        <label class="block space-y-2">
          <span class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">Favorite artists</span>
          <input
            :value="favoriteArtistsText"
            class="h-12 w-full border border-meadow-line bg-meadow-panel px-3 text-[14px] text-meadow-text outline-none transition focus:border-meadow-lineStrong"
            type="text"
            placeholder="BTS, SZA, Kaytranada"
            @input="$emit('update:favoriteArtistsText', ($event.target as HTMLInputElement).value)"
          />
        </label>

        <label class="block space-y-2">
          <span class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">Notes</span>
          <textarea
            :value="notes"
            class="min-h-[132px] w-full border border-meadow-line bg-meadow-panel px-3 py-3 text-[14px] leading-6 text-meadow-text outline-none transition focus:border-meadow-lineStrong"
            rows="4"
            placeholder="Optional note about what you collect, what you replay, or what a perfect seed feels like."
            @input="$emit('update:notes', ($event.target as HTMLTextAreaElement).value)"
          />
        </label>
      </div>
    </BaseModule>
  </div>
</template>

<script setup lang="ts">
import BaseModule from '@/components/base/BaseModule.vue';

defineProps<{
  favoriteGenres: string[];
  discoveryModes: string[];
  favoriteArtistsText: string;
  notes: string;
  energyLevel: string | null;
  favoriteDecade: string | null;
}>();

defineEmits<{
  (event: 'toggleGenre', value: string): void;
  (event: 'toggleDiscoveryMode', value: string): void;
  (event: 'update:favoriteArtistsText', value: string): void;
  (event: 'update:notes', value: string): void;
  (event: 'update:energyLevel', value: string | null): void;
  (event: 'update:favoriteDecade', value: string | null): void;
}>();

const genreOptions = ['Hip-Hop', 'R&B', 'Pop', 'House', 'Afrobeats', 'Jazz', 'Indie', 'Ambient'];
const discoveryOptions = ['Hidden gems', 'Late-night mood', 'Local scenes', 'Club energy', 'Lyrics first', 'Instrumental texture'];
const energyOptions = ['Low', 'Mid', 'High'];
const decadeOptions = ['80s', '90s', '00s', '10s', '20s', 'Any'];
</script>