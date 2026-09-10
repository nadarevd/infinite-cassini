<template>
  <ion-page>
    <ion-content :fullscreen="true">
      <div v-if="isLoading" class="flex min-h-[100svh] flex-col items-center justify-center gap-4 bg-black px-4 text-white">
          <BaseLoaderIcon :size="72" label="Loading artist profile" />
          <p class="font-mono text-[11px] uppercase tracking-[0.16em] text-white/70">Loading Artist Profile</p>
      </div>

      <div v-else class="min-h-full bg-black text-white">
        <section class="relative h-56 overflow-hidden border-b border-white/10">
          <img
            v-if="displayBannerUrl"
            :src="displayBannerUrl"
            alt="Artist banner"
            class="h-full w-full object-cover opacity-85"
          />
          <div v-else class="flex h-full w-full items-center justify-center bg-gradient-to-br from-[#1b1b1b] to-[#0a0a0a]">
            <span class="font-mono text-[11px] uppercase tracking-[0.2em] text-white/50">No Banner</span>
          </div>

          <div class="pointer-events-none absolute inset-0 bg-gradient-to-b from-black/20 via-black/45 to-black"></div>

          <button
            type="button"
            class="absolute left-3 top-3 z-10 flex h-11 w-11 items-center justify-center rounded-full border border-white/20 bg-black/55 text-white transition active:scale-[0.97]"
            aria-label="Go back"
            @click="goBack"
          >
            <ion-icon :icon="chevronBack" class="text-[20px]"></ion-icon>
          </button>
        </section>

        <section class="mx-auto w-full max-w-5xl px-3 pb-12 pt-5 sm:pt-6">
          <div class="text-center">
            <h1 class="font-mono text-[40px] font-semibold uppercase tracking-[-0.04em] text-white sm:text-[48px]">
              {{ artistName }}
            </h1>
            <div class="mt-3 flex items-center justify-center gap-4 text-[13px] text-white/78 sm:gap-6">
              <p v-if="profile?.subscribers" class="font-mono uppercase tracking-[0.08em]">{{ profile.subscribers }} subscribers</p>
              <p class="font-mono uppercase tracking-[0.08em]">{{ totalReleases }} releases</p>
            </div>
            <div class="mt-4 flex items-center justify-center gap-3">
              <a
                :href="artistMusicUrl"
                target="_blank"
                rel="noopener noreferrer"
                class="inline-flex items-center border border-white/25 px-4 py-2 font-mono text-[12px] uppercase tracking-[0.12em] text-white transition-colors hover:bg-white/10"
              >
                Visit Page
              </a>
              <a
                :href="artistSearchUrl"
                target="_blank"
                rel="noopener noreferrer"
                class="inline-flex items-center border border-white/15 px-4 py-2 font-mono text-[12px] uppercase tracking-[0.12em] text-white/90 transition-colors hover:bg-white/10"
              >
                Open Search
              </a>
            </div>
          </div>

          <section class="mt-7 space-y-3">
            <div class="flex items-center justify-between">
              <h2 class="font-mono text-[20px] uppercase tracking-[-0.02em]">Albums</h2>
              <span class="font-mono text-[10px] uppercase tracking-[0.16em] text-white/55">{{ albums.length }}</span>
            </div>
            <div class="grid grid-cols-2 gap-3 sm:grid-cols-4">
              <article
                v-for="album in albums"
                :key="`album-${album.browseId || album.title}`"
                class="space-y-2"
              >
                <div class="aspect-square overflow-hidden border border-white/15 bg-[#111]">
                  <img
                    v-if="album.artworkUrl"
                    :src="album.artworkUrl"
                    :alt="album.title"
                    class="h-full w-full object-cover"
                  />
                </div>
                <p class="truncate text-[12px] font-semibold text-white">{{ album.title }}</p>
                <p class="text-[11px] text-white/60">{{ getAlbumMetaLabel(album) }}</p>
              </article>
            </div>
            <p v-if="!isLoading && !albums.length" class="text-[13px] text-white/65">No albums were returned by the provider for this artist.</p>
          </section>

          <section class="mt-8 space-y-3">
            <div class="flex items-center justify-between">
              <h2 class="font-mono text-[20px] uppercase tracking-[-0.02em]">Singles & EPs</h2>
              <span class="font-mono text-[10px] uppercase tracking-[0.16em] text-white/55">{{ singles.length }}</span>
            </div>
            <div class="grid grid-cols-2 gap-3 sm:grid-cols-4">
              <article
                v-for="release in singles"
                :key="`single-${release.browseId || release.title}`"
                class="space-y-2"
              >
                <div class="aspect-square overflow-hidden border border-white/15 bg-[#111]">
                  <img
                    v-if="release.artworkUrl"
                    :src="release.artworkUrl"
                    :alt="release.title"
                    class="h-full w-full object-cover"
                  />
                </div>
                <p class="truncate text-[12px] font-semibold text-white">{{ release.title }}</p>
                <p class="text-[11px] text-white/60">{{ getSingleMetaLabel(release) }}</p>
              </article>
            </div>
            <p v-if="!isLoading && !singles.length" class="text-[13px] text-white/65">No singles or EPs were returned by the provider for this artist.</p>
          </section>

          <section class="mt-8 space-y-3">
            <h2 class="font-mono text-[20px] uppercase tracking-[-0.02em]">About</h2>
            <div class="border border-white/15 bg-white/[0.02] p-3">
              <p class="whitespace-pre-wrap text-[13px] leading-6 text-white/82">
                {{ displayDescription }}
              </p>
            </div>
          </section>

          <div v-if="errorMessage" class="mt-8 border border-[#763737] bg-[#2a1414] px-3 py-4 text-[13px] text-[#ffb8b8]">
            {{ errorMessage }}
          </div>
        </section>
      </div>
    </ion-content>
  </ion-page>
</template>

<script setup lang="ts">
import { computed, onMounted, ref } from 'vue';
import { useRoute, useRouter } from 'vue-router';
import { IonContent, IonIcon, IonPage } from '@ionic/vue';
import { chevronBack } from 'ionicons/icons';
import { TAB_PATHS } from '@/router/paths';
import { fetchArtistProfile } from '@/services/musicCatalog';
import type { MusicArtistProfile, MusicArtistRelease } from '@/types/music';
import BaseLoaderIcon from '@/components/base/BaseLoaderIcon.vue';

const route = useRoute();
const router = useRouter();

const profile = ref<MusicArtistProfile | null>(null);
const isLoading = ref(true);
const errorMessage = ref('');

const artistName = computed(() => {
  const raw = route.params.artistName;
  if (typeof raw !== 'string') return 'Unknown Artist';
  return decodeURIComponent(raw);
});

const queryFallbackArtwork = computed(() => {
  const value = route.query.artwork;
  return typeof value === 'string' ? value : '';
});

const albums = computed<MusicArtistRelease[]>(() => profile.value?.albums || []);
const singles = computed<MusicArtistRelease[]>(() => profile.value?.singles || []);

const totalReleases = computed(() => albums.value.length + singles.value.length);
const YEAR_PATTERN = /^\d{4}$/;
const RELEASE_TYPE_PATTERN = /^(single|ep|album|compilation|live|remix|soundtrack)$/i;

const artistSearchUrl = computed(() => `https://music.youtube.com/search?q=${encodeURIComponent(artistName.value)}`);
const artistMusicUrl = computed(() => {
  const firstRelease = albums.value[0] || singles.value[0];
  if (firstRelease?.browseId) return `https://music.youtube.com/browse/${encodeURIComponent(firstRelease.browseId)}`;
  return artistSearchUrl.value;
});

const displayBannerUrl = computed(() => {
  return profile.value?.imageUrl || profile.value?.bannerUrl || albums.value[0]?.artworkUrl || queryFallbackArtwork.value || '';
});

const displayDescription = computed(() => {
  if (profile.value?.description?.trim()) return profile.value.description;
  return `No public artist description is available yet for ${artistName.value}.`;
});

const normalizeReleaseMeta = (release: MusicArtistRelease) => {
  const yearValue = release.year?.trim() || '';
  const typeValue = release.type?.trim() || '';

  const normalizedYear = YEAR_PATTERN.test(yearValue)
    ? yearValue
    : YEAR_PATTERN.test(typeValue)
      ? typeValue
      : '';

  const normalizedType = RELEASE_TYPE_PATTERN.test(typeValue)
    ? typeValue
    : RELEASE_TYPE_PATTERN.test(yearValue)
      ? yearValue
      : '';

  return {
    year: normalizedYear,
    type: normalizedType,
  };
};

const getAlbumMetaLabel = (release: MusicArtistRelease) => {
  const { year, type } = normalizeReleaseMeta(release);
  return year || type || 'Unknown year';
};

const getSingleMetaLabel = (release: MusicArtistRelease) => {
  const { year, type } = normalizeReleaseMeta(release);

  if (type && year) return `${type} • ${year}`;
  return type || year || 'Single';
};

const goBack = async () => {
  if (window.history.length > 1) {
    await router.back();
    return;
  }

  await router.replace(TAB_PATHS.explore);
};

onMounted(async () => {
  try {
    profile.value = await fetchArtistProfile(artistName.value);
  } catch (error) {
    errorMessage.value = error instanceof Error ? error.message : 'Unable to load artist profile.';
  } finally {
    isLoading.value = false;
  }
});
</script>
