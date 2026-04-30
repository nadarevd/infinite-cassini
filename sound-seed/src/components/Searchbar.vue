<template>
    <div>
      <div class="absolute top-0 z-[1000] w-full px-3 pt-3">
        <div class="relative min-w-0">
          <div class="relative min-w-0 flex-1">
            <div class="rounded-ss border border-ss-hairline bg-ss-surface/95">
            <ion-searchbar
              placeholder="Search a song to drop..."
              class="custom-searchbar flex-1 h-full"
              :value="searchQuery"
              @ionInput="handleSearchInput"
              @ionClear="clearSearch"
              :debounce="0"
            >
            </ion-searchbar>
            </div>

            <div
              v-if="searchQuery.trim().length > 1"
              class="pointer-events-none absolute inset-y-0 right-12 flex items-center"
            >
              <div
                class="rounded-full border border-white/10 bg-black/50 px-2.5 py-1 text-[10px] uppercase tracking-[0.18em]"
                :class="isSearching ? 'text-ss-green' : 'text-ss-text3'"
              >
                {{ isSearching ? 'Searching' : tracks.length ? `${tracks.length} found` : hasSearched ? 'No match' : 'Ready' }}
              </div>
            </div>

            <Transition name="search-panel">
              <div v-if="showResultsPanel" class="absolute left-0 right-0 top-[calc(100%+0.65rem)]">
                <BaseItemList
                  :tracks="tracks"
                  :loading="isSearching"
                  :query="searchQuery.trim()"
                  :has-searched="hasSearched"
                  :error="searchError"
                  @select="handleSelectTrack"
                />
              </div>
            </Transition>
          </div>
        </div>
      </div>

      <div
        v-if="isPlanting"
        class="fixed inset-0 z-[1300] flex items-center justify-center bg-black/70 px-6 backdrop-blur-sm"
      >
        <div class="w-full max-w-sm rounded-ss border border-ss-hairline bg-ss-surface px-5 py-6 text-center shadow-[0_30px_100px_rgba(0,0,0,0.45)]">
          <div class="mx-auto flex h-16 w-16 items-center justify-center rounded-full border border-ss-hairline bg-white/[0.04]">
            <ion-spinner name="crescent" class="text-ss-green" />
          </div>
          <p class="mt-5 text-[28px] font-semibold uppercase tracking-[0.18em] text-white">Planting Seed</p>
          <p class="mt-3 text-[14px] leading-6 text-ss-text3">
            Locking in the track, location, and note for nearby listeners.
          </p>
        </div>
      </div>

      <SeedDropConfirmationOverlay
        :is-open="isConfirmationOpen"
        :track="confirmationTrack"
        @close="closeConfirmation"
        @plant-another="handlePlantAnother"
      />
    </div>
</template>

<script setup lang="ts">
import { useSeedStore } from '@/stores/seeds';
import { IonSearchbar, IonSpinner, toastController, modalController } from '@ionic/vue';
import DropSeedModal from './DropSeedModal.vue';
import BaseItemList from './BaseItemList.vue';
import SeedDropConfirmationOverlay from './SeedDropConfirmationOverlay.vue';
import { computed, ref } from 'vue';
import { useRouter } from 'vue-router';
import { searchTracks } from '@/services/spotify';

const seedStore = useSeedStore();
const router = useRouter();

const tracks = ref<any[]>([]);
const searchQuery = ref('');
const isSearching = ref(false);
const hasSearched = ref(false);
const searchError = ref<string | null>(null);
const isPlanting = ref(false);
const isConfirmationOpen = ref(false);
const confirmationTrack = ref<any | null>(null);
let searchTimeout: number | undefined;
let latestSearchToken = 0;

const showResultsPanel = computed(() => {
  const hasQuery = searchQuery.value.trim().length > 1;
  return hasQuery || isSearching.value || tracks.value.length > 0 || hasSearched.value || Boolean(searchError.value);
});

const runSearch = async (query: string, token: number) => {
  try {
    const results = await searchTracks(query);
    if (token !== latestSearchToken) return;

    tracks.value = results;
    hasSearched.value = true;
    searchError.value = null;
  } catch (e: any) {
    if (token !== latestSearchToken) return;

    console.error(e);
    tracks.value = [];
    hasSearched.value = true;
    searchError.value = 'Unable to search right now. Try again in a moment.';

    if (e.message === 'SPOTIFY_AUTH_EXPIRED' || e.message === 'SPOTIFY_LINK_REQUIRED') {
      const toast = await toastController.create({
        message: e.message === 'SPOTIFY_LINK_REQUIRED'
          ? 'Connect Spotify in setup before searching for tracks.'
          : 'Spotify access needs attention. Reconnect Spotify to keep searching.',
        duration: 3000,
        color: 'warning',
        position: 'top'
      });
      await toast.present();
      router.push('/setup/spotify');
    }
  } finally {
    if (token === latestSearchToken) {
      isSearching.value = false;
    }
  }
};

const handleSearchInput = (event: CustomEvent) => {
  const query = (event.detail.value || '').trimStart();
  searchQuery.value = query;

  if (searchTimeout) {
    window.clearTimeout(searchTimeout);
  }

  if (query.length <= 1) {
    latestSearchToken += 1;
    isSearching.value = false;
    hasSearched.value = false;
    searchError.value = null;
    tracks.value = [];
    return;
  }

  const currentToken = latestSearchToken + 1;
  latestSearchToken = currentToken;
  isSearching.value = true;
  searchError.value = null;

  searchTimeout = window.setTimeout(() => {
    runSearch(query, currentToken);
  }, 320);
};

const clearSearch = () => {
  if (searchTimeout) {
    window.clearTimeout(searchTimeout);
  }

  searchQuery.value = '';
  isSearching.value = false;
  hasSearched.value = false;
  searchError.value = null;
  tracks.value = [];
};

const handleSelectTrack = async (track: any) => {
  const modal = await modalController.create({
    component: DropSeedModal,
    componentProps: { track },
    initialBreakpoint: 0.85,
    breakpoints: [0, 0.85, 1],
  });

  modal.present();

  const { data, role } = await modal.onWillDismiss();

  if (role === 'confirm' && data) {
    isPlanting.value = true;

    try {
      const droppedSeed = await seedStore.dropSeed(data.track, data.message);

      if (!droppedSeed) {
        const toast = await toastController.create({
          message: 'Failed to plant this seed. Try again.',
          duration: 2200,
          color: 'danger',
          position: 'top'
        });
        await toast.present();
        return;
      }

      confirmationTrack.value = data.track;
      isConfirmationOpen.value = true;
      clearSearch();
    } finally {
      isPlanting.value = false;
    }
  }
};

const closeConfirmation = () => {
  isConfirmationOpen.value = false;
};

const handlePlantAnother = () => {
  isConfirmationOpen.value = false;
  confirmationTrack.value = null;
};
</script>


<style scoped>
.custom-searchbar {
  --background: rgba(9, 7, 7, 0.92);
  --border-radius: 0;
  --box-shadow: none;
  --clear-button-color: #f5f0ee;
  --color: #f5f0ee;
  --icon-color: #8f8a86;
  --placeholder-color: #8f8a86;
  --placeholder-opacity: 1;
  --padding-start: 12px;
  --padding-end: 48px;
  margin: 0;
  border: 0;
}

:deep(.searchbar-input-container) {
  min-height: 48px;
}

:deep(.searchbar-input) {
  font-size: 16px;
  letter-spacing: 0.04em;
}

.search-panel-enter-active,
.search-panel-leave-active {
  transition: opacity 180ms ease, transform 180ms ease;
}

.search-panel-enter-from,
.search-panel-leave-to {
  opacity: 0;
  transform: translateY(-8px);
}
</style>