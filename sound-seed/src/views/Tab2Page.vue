<template>
  <ion-page>
    <ion-content :fullscreen="true" :scroll-y="false">
      <div class="tab2-layout">
        <div id="garden-map" class="map-area"></div>

        <!-- Bottom panel -->
        <div class="seed-panel">

          <!-- ── LIST VIEW ── -->
          <transition name="panel-slide">
            <div v-if="!selectedSeed" class="panel-view">
              <div class="sheet-handle"></div>

              <div class="px-3 pb-2">
                <ion-segment
                  :value="selectedSegment"
                  @ionChange="selectedSegment = ($event.detail.value as any)"
                  class="segment-compact"
                >
                  <ion-segment-button value="dropped">
                    <ion-label>Dropped</ion-label>
                  </ion-segment-button>
                  <ion-segment-button value="collected">
                    <ion-label>Collected</ion-label>
                  </ion-segment-button>
                </ion-segment>
              </div>

              <div class="seed-list">
                <!-- Skeleton rows -->
                <template v-if="isGardenLoading">
                  <div v-for="i in 4" :key="i" class="skeleton-row">
                    <div class="skeleton-art"></div>
                    <div class="flex-1 flex flex-col gap-2">
                      <div class="skeleton-line" style="width: 65%"></div>
                      <div class="skeleton-line" style="width: 40%"></div>
                    </div>
                  </div>
                </template>

                <!-- Empty state -->
                <div v-else-if="filteredSeeds.length === 0" class="empty-state">
                  <p>{{ selectedSegment === 'collected' ? 'No seeds collected yet.' : 'No seeds dropped yet.' }}</p>
                </div>

                <!-- Seed rows -->
                <template v-else>
                  <div
                    v-for="seed in filteredSeeds"
                    :key="seed.id"
                    class="seed-row-item"
                    @click="openSeedDetail(seed)"
                  >
                    <img :src="seed.album_art_url" class="seed-thumb" />
                    <div class="flex-1 min-w-0">
                      <p class="text-white text-sm font-semibold truncate">{{ seed.track_name }}</p>
                      <p class="text-ss-text2 text-xs truncate">{{ seed.artist_name }}</p>
                    </div>
                    <div class="flex flex-col items-end gap-1.5 flex-shrink-0">
                      <span
                        class="text-[0.6rem] font-bold uppercase tracking-wider px-1.5 py-0.5 rounded"
                        :class="seed.is_collected ? 'bg-ss-green/10 text-ss-green' : 'bg-ss-blue/10 text-ss-blue'"
                      >{{ seed.is_collected ? 'Collected' : 'Dropped' }}</span>
                      <span class="text-ss-text3 text-[0.65rem]">{{ seed.pick_ups || 0 }} picks</span>
                    </div>
                  </div>
                </template>
              </div>
            </div>
          </transition>

          <!-- ── DETAIL VIEW ── -->
          <transition name="panel-slide-in">
            <div v-if="selectedSeed" class="panel-view">
              <!-- Detail header -->
              <div class="detail-header">
                <button @click="closeSeedDetail" class="detail-back-btn">
                  <ion-icon :icon="arrowBack" class="text-base" />
                  <span>Back</span>
                </button>
              </div>

              <!-- Detail body -->
              <div class="detail-body">
                <div class="flex gap-3 items-center mb-4">
                  <img :src="selectedSeed.album_art_url" class="w-16 h-16 rounded-ss border border-ss-border flex-shrink-0 object-cover" />
                  <div class="flex-1 min-w-0">
                    <p class="text-white font-extrabold text-base truncate leading-tight">{{ selectedSeed.track_name }}</p>
                    <p class="text-ss-text2 text-sm truncate">{{ selectedSeed.artist_name }}</p>
                    <span
                      class="inline-block mt-1 text-[0.6rem] font-bold uppercase tracking-wider px-1.5 py-0.5 rounded"
                      :class="selectedSeed.is_collected ? 'bg-ss-green/10 text-ss-green' : 'bg-ss-blue/10 text-ss-blue'"
                    >{{ selectedSeed.is_collected ? 'In your collection' : 'Dropped by you' }}</span>
                  </div>
                </div>

                <div v-if="selectedSeed.message" class="bg-ss-surface2 border border-ss-border rounded-ss p-3 mb-4">
                  <p class="text-ss-text2 text-sm italic">&ldquo;{{ selectedSeed.message }}&rdquo;</p>
                </div>

                <div class="grid grid-cols-3 gap-2 mb-4">
                  <div class="stat-mini">
                    <span class="stat-mini-val text-ss-green">{{ selectedSeed.pick_ups || 0 }}</span>
                    <span class="stat-mini-label">Pick-ups</span>
                  </div>
                  <div class="stat-mini">
                    <span class="stat-mini-val">{{ timeAgo(selectedSeed.created_at) }}</span>
                    <span class="stat-mini-label">Dropped</span>
                  </div>
                  <div class="stat-mini">
                    <span
                      class="stat-mini-val"
                      :class="isExpiringSoon(selectedSeed) ? 'text-red-400' : 'text-ss-text2'"
                    >{{ timeUntil(selectedSeed.expires_at) }}</span>
                    <span class="stat-mini-label">Expires</span>
                  </div>
                </div>

                <a
                  :href="`https://open.spotify.com/track/${selectedSeed.spotify_track_id}`"
                  target="_blank"
                  rel="noopener noreferrer"
                  class="flex items-center justify-center gap-2 w-full py-3 rounded-ss bg-ss-green text-black font-bold text-sm active:scale-[0.98] transition-transform"
                >
                  <ion-icon :icon="musicalNotes" class="text-base" />
                  Open in Spotify
                </a>
              </div>
            </div>
          </transition>

        </div>
      </div>
    </ion-content>
  </ion-page>
</template>

<script setup lang="ts">
import {
  IonPage, IonContent, IonSegment, IonSegmentButton, IonLabel, IonIcon,
  onIonViewDidEnter, onIonViewWillLeave
} from '@ionic/vue';
import { ref, shallowRef, computed, onUnmounted } from 'vue';
import mapboxgl from 'mapbox-gl';
import 'mapbox-gl/dist/mapbox-gl.css';
import { useSeedStore, type Seed } from '@/stores/seeds';
import { useMapStore } from '@/stores/map';
import { arrowBack, musicalNotes } from 'ionicons/icons';

const seedStore = useSeedStore();
const mapStore = useMapStore();

const gardenMap = shallowRef<mapboxgl.Map | null>(null);
const gardenMarkers = shallowRef<mapboxgl.Marker[]>([]);
const isMapInitialized = ref(false);
const isMapStyleLoaded = ref(false);
const isGardenLoading = ref(false);
const selectedSegment = ref<'collected' | 'dropped'>('dropped');
const selectedSeed = ref<Seed | null>(null);

const filteredSeeds = computed(() => {
  if (selectedSegment.value === 'collected') {
    return seedStore.gardenSeeds.filter(s => s.is_collected);
  }
  return seedStore.gardenSeeds.filter(s => s.is_placed);
});

// ── Seed detail ──

const openSeedDetail = (seed: Seed) => {
  selectedSeed.value = seed;
  const coords = parseSeedCoords(seed.location);
  if (coords && gardenMap.value) {
    gardenMap.value.flyTo({ center: coords, zoom: 16, essential: true });
  }
};

const closeSeedDetail = () => {
  selectedSeed.value = null;
};

// ── Time helpers ──

const timeAgo = (dateStr?: string) => {
  if (!dateStr) return '—';
  const diff = Date.now() - new Date(dateStr).getTime();
  const mins = Math.floor(diff / 60000);
  if (mins < 1) return 'Just now';
  if (mins < 60) return `${mins}m ago`;
  const h = Math.floor(mins / 60);
  if (h < 24) return `${h}h ago`;
  return `${Math.floor(h / 24)}d ago`;
};

const timeUntil = (dateStr?: string) => {
  if (!dateStr) return '—';
  const diff = new Date(dateStr).getTime() - Date.now();
  if (diff <= 0) return 'Expired';
  const h = Math.floor(diff / 3600000);
  if (h < 24) return `${h}h`;
  return `${Math.floor(h / 24)}d`;
};

const isExpiringSoon = (seed: Seed) => {
  if (!seed.expires_at) return false;
  return new Date(seed.expires_at).getTime() - Date.now() < 24 * 3600000;
};

// ── Map helpers ──

const parseSeedCoords = (location: string | any): [number, number] | null => {
  if (typeof location === 'object' && Array.isArray(location.coordinates)) {
    return location.coordinates as [number, number];
  }
  if (typeof location !== 'string') return null;
  const match = location.match(/POINT\(([-\d.]+) ([-\d.]+)\)/);
  if (!match) return null;
  return [parseFloat(match[1]), parseFloat(match[2])];
};

const initGardenMap = () => {
  if (isMapInitialized.value) return;

  const loc = mapStore.userLocation;
  const center: [number, number] = loc
    ? [loc.longitude, loc.latitude]
    : [-79.3832, 43.6532];

  mapboxgl.accessToken = import.meta.env.VITE_MAPBOX_TOKEN;

  gardenMap.value = new mapboxgl.Map({
    container: 'garden-map',
    style: 'mapbox://styles/quadralift/cme4nh21m01md01qp9u63bp9e',
    center,
    zoom: 13,
  });

  gardenMap.value.on('load', () => {
    gardenMap.value?.resize();
    isMapStyleLoaded.value = true;
    // If seeds already loaded, plot them now
    if (seedStore.gardenSeeds.length > 0) {
      plotGardenSeeds();
    }
  });

  isMapInitialized.value = true;
};

const plotGardenSeeds = () => {
  if (!gardenMap.value || !isMapStyleLoaded.value) return;

  gardenMarkers.value.forEach(m => m.remove());
  gardenMarkers.value = [];

  for (const seed of seedStore.gardenSeeds) {
    const coords = parseSeedCoords(seed.location);
    if (!coords) continue;

    const el = document.createElement('div');
    el.style.cssText = `
      width: 38px; height: 38px;
      border-radius: 6px;
      border: 2px solid ${seed.is_collected ? '#1DB954' : '#007AFF'};
      background-image: url(${seed.album_art_url});
      background-size: cover;
      cursor: pointer;
      box-shadow: 0 2px 8px rgba(0,0,0,0.5);
    `;

    el.addEventListener('click', () => openSeedDetail(seed));

    const marker = new mapboxgl.Marker({ element: el })
      .setLngLat(coords)
      .addTo(gardenMap.value!);

    gardenMarkers.value.push(marker);
  }
};

// ── Ionic lifecycle ──

onIonViewDidEnter(async () => {
  initGardenMap();
  gardenMap.value?.resize();

  isGardenLoading.value = true;
  await seedStore.fetchGardenSeeds();
  isGardenLoading.value = false;

  // Plot only if style is already loaded (otherwise the 'load' event handler will do it)
  if (isMapStyleLoaded.value) {
    plotGardenSeeds();
  }
});

onIonViewWillLeave(() => {
  selectedSeed.value = null;
});

onUnmounted(() => {
  gardenMarkers.value.forEach(m => m.remove());
  gardenMap.value?.remove();
  gardenMap.value = null;
  isMapInitialized.value = false;
  isMapStyleLoaded.value = false;
});
</script>

<style scoped>
.tab2-layout {
  position: absolute;
  inset: 0;
  display: flex;
  flex-direction: column;
}

.map-area {
  flex: 1;
  min-height: 0;
}

.seed-panel {
  flex-shrink: 0;
  height: 46vh;
  display: flex;
  flex-direction: column;
  overflow: hidden;
  background: var(--ss-bg);
  border-top: 1px solid var(--ss-border);
  position: relative;
}

.panel-view {
  position: absolute;
  inset: 0;
  display: flex;
  flex-direction: column;
  overflow: hidden;
}

.sheet-handle {
  width: 36px;
  height: 4px;
  border-radius: 2px;
  background: var(--ss-border);
  margin: 10px auto 4px;
  flex-shrink: 0;
}

.segment-compact {
  --background: var(--ss-surface-2);
  margin: 0;
}

.seed-list {
  overflow-y: auto;
  flex: 1;
  min-height: 0;
  padding: 4px 0 8px;
}

.seed-row-item {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 10px 12px;
  cursor: pointer;
  transition: background 0.12s;
}

.seed-row-item:active {
  background: var(--ss-surface-1);
}

.seed-thumb {
  width: 44px;
  height: 44px;
  border-radius: 6px;
  object-fit: cover;
  flex-shrink: 0;
  border: 1px solid var(--ss-border);
}

/* Skeleton */
.skeleton-row {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 10px 12px;
}

.skeleton-art {
  width: 44px;
  height: 44px;
  border-radius: 6px;
  flex-shrink: 0;
  background: var(--ss-surface-2);
  animation: shimmer 1.4s infinite;
}

.skeleton-line {
  height: 10px;
  border-radius: 4px;
  background: var(--ss-surface-2);
  animation: shimmer 1.4s infinite;
}

@keyframes shimmer {
  0%, 100% { opacity: 0.5; }
  50% { opacity: 1; }
}

.empty-state {
  display: flex;
  align-items: center;
  justify-content: center;
  height: 100px;
  color: var(--ss-text-3);
  font-size: 0.85rem;
  text-align: center;
  padding: 0 24px;
}

/* Detail view */
.detail-header {
  flex-shrink: 0;
  padding: 12px 12px 4px;
  border-bottom: 1px solid var(--ss-border);
}

.detail-back-btn {
  display: flex;
  align-items: center;
  gap: 6px;
  color: var(--ss-text-2);
  font-size: 0.85rem;
  font-weight: 600;
  padding: 4px 0;
}

.detail-body {
  flex: 1;
  overflow-y: auto;
  padding: 12px 12px 16px;
}

.stat-mini {
  background: var(--ss-surface-1);
  border: 1px solid var(--ss-border);
  border-radius: 6px;
  padding: 8px 6px;
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 2px;
}

.stat-mini-val {
  font-size: 1rem;
  font-weight: 800;
  color: var(--ss-text);
  line-height: 1;
}

.stat-mini-label {
  font-size: 0.65rem;
  color: var(--ss-text-3);
  text-transform: uppercase;
  letter-spacing: 0.05em;
}

/* Panel slide transitions */
.panel-slide-enter-active,
.panel-slide-leave-active,
.panel-slide-in-enter-active,
.panel-slide-in-leave-active {
  transition: transform 0.22s ease, opacity 0.22s ease;
}

.panel-slide-enter-from { transform: translateX(-100%); opacity: 0; }
.panel-slide-leave-to   { transform: translateX(-100%); opacity: 0; }
.panel-slide-in-enter-from { transform: translateX(100%); opacity: 0; }
.panel-slide-in-leave-to   { transform: translateX(100%); opacity: 0; }
</style>

<style scoped>
.tab2-layout {
  position: absolute;
  inset: 0;
  display: flex;
  flex-direction: column;
}

.map-area {
  flex: 1;
  min-height: 0;
}

.seed-panel {
  flex-shrink: 0;
  max-height: 45vh;
  display: flex;
  flex-direction: column;
  overflow: hidden;
  background: var(--ss-bg);
  border-top: 1px solid var(--ss-border);
}

.sheet-handle {
  width: 36px;
  height: 4px;
  border-radius: 2px;
  background: var(--ss-border);
  margin: 10px auto 6px;
}

.seed-list {
  overflow-y: auto;
  flex: 1;
  min-height: 0;
}

.empty-state {
  display: flex;
  align-items: center;
  justify-content: center;
  height: 120px;
  color: var(--ss-text-3);
  font-size: 0.85rem;
}

.seed-item {
  --padding-start: 12px;
  --inner-padding-end: 12px;
}

.seed-message {
  font-style: italic;
  color: var(--ss-text-3);
  font-size: 0.8em;
}
</style>