<template>
  <ion-page>
    <ion-content :fullscreen="true" :scroll-y="false">
      <div class="tab2-layout">
        <div id="garden-map" class="map-area"></div>

        <!-- Bottom panel with seed lists -->
        <div class="seed-panel">
          <div class="sheet-handle"></div>

          <ion-segment :value="selectedSegment" @ionChange="selectedSegment = ($event.detail.value as any)">
            <ion-segment-button value="dropped">
              <ion-label>Seeds Dropped</ion-label>
            </ion-segment-button>
            <ion-segment-button value="collected">
              <ion-label>Seeds Collected</ion-label>
            </ion-segment-button>
          </ion-segment>

          <div class="seed-list">
            <div v-if="seedStore.isLoading" class="empty-state">
              <ion-spinner name="crescent" />
            </div>
            <div v-else-if="filteredSeeds.length === 0" class="empty-state">
              <p>{{ selectedSegment === 'collected' ? 'No seeds collected yet.' : 'No seeds dropped yet.' }}</p>
            </div>
            <ion-list v-else lines="none" class="ion-no-padding">
              <ion-item v-for="seed in filteredSeeds" :key="seed.id" class="seed-item" button @click="flyToSeed(seed)">
                <ion-thumbnail slot="start">
                  <img :src="seed.album_art_url" :alt="seed.track_name" />
                </ion-thumbnail>
                <ion-label>
                  <h2>{{ seed.track_name }}</h2>
                  <p>{{ seed.artist_name }}</p>
                  <p v-if="seed.message" class="seed-message">{{ seed.message }}</p>
                </ion-label>
              </ion-item>
            </ion-list>
          </div>
        </div>
      </div>
    </ion-content>
  </ion-page>
</template>

<script setup lang="ts">
import {
  IonPage, IonContent, IonSegment, IonSegmentButton, IonLabel,
  IonList, IonItem, IonThumbnail, IonSpinner,
  onIonViewDidEnter, onIonViewWillLeave
} from '@ionic/vue';
import { ref, computed, onUnmounted } from 'vue';
import mapboxgl from 'mapbox-gl';
import 'mapbox-gl/dist/mapbox-gl.css';
import { useSeedStore, type Seed } from '@/stores/seeds';
import { useMapStore } from '@/stores/map';

const seedStore = useSeedStore();
const mapStore = useMapStore();

const gardenMap = ref<mapboxgl.Map | null>(null);
const gardenMarkers = ref<mapboxgl.Marker[]>([]);
const isMapInitialized = ref(false);
const selectedSegment = ref<'collected' | 'dropped'>('dropped');

const filteredSeeds = computed(() => {
  if (selectedSegment.value === 'collected') {
    return seedStore.gardenSeeds.filter(s => s.is_collected);
  }
  return seedStore.gardenSeeds.filter(s => s.is_placed);
});

// ── Map helpers ──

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

  // Resize after the map style finishes loading to fix canvas dimensions
  gardenMap.value.on('load', () => {
    gardenMap.value?.resize();
  });

  isMapInitialized.value = true;
};

const plotGardenSeeds = () => {
  if (!gardenMap.value) return;

  // Clear old markers
  gardenMarkers.value.forEach(m => m.remove());
  gardenMarkers.value = [];

  for (const seed of seedStore.gardenSeeds) {
    const coords = parseSeedCoords(seed.location);
    if (!coords) continue;

    const el = document.createElement('div');
    el.className = 'garden-marker';
    el.style.width = '36px';
    el.style.height = '36px';
    el.style.borderRadius = '6px';
    el.style.border = seed.is_collected ? '2px solid #1DB954' : '2px solid #007AFF';
    el.style.backgroundImage = `url(${seed.album_art_url})`;
    el.style.backgroundSize = 'cover';
    el.style.cursor = 'pointer';

    const marker = new mapboxgl.Marker({ element: el })
      .setLngLat(coords)
      .addTo(gardenMap.value!);

    gardenMarkers.value.push(marker);
  }
};

const flyToSeed = (seed: Seed) => {
  const coords = parseSeedCoords(seed.location);
  if (coords && gardenMap.value) {
    gardenMap.value.flyTo({ center: coords, zoom: 16, essential: true });
  }
};

const parseSeedCoords = (location: string | any): [number, number] | null => {
  if (typeof location === 'object' && Array.isArray(location.coordinates)) {
    return location.coordinates as [number, number];
  }
  if (typeof location !== 'string') return null;
  const match = location.match(/POINT\(([-\d.]+) ([-\d.]+)\)/);
  if (!match) return null;
  return [parseFloat(match[1]), parseFloat(match[2])];
};

// ── Ionic lifecycle ──

onIonViewDidEnter(async () => {
  initGardenMap();
  gardenMap.value?.resize();

  await seedStore.fetchGardenSeeds();
  plotGardenSeeds();
});

onIonViewWillLeave(() => {
  // nothing to tear down between tab switches
});

onUnmounted(() => {
  gardenMarkers.value.forEach(m => m.remove());
  gardenMap.value?.remove();
  gardenMap.value = null;
  isMapInitialized.value = false;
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
  max-height: 45vh;
  display: flex;
  flex-direction: column;
  overflow: hidden;
  background: var(--ion-background-color, #121212);
  border-top-left-radius: 16px;
  border-top-right-radius: 16px;
  box-shadow: 0 -4px 20px rgba(0,0,0,0.4);
}

.sheet-handle {
  width: 36px;
  height: 4px;
  border-radius: 2px;
  background: var(--ion-color-medium);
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
  color: var(--ion-color-medium);
}

.seed-item {
  --padding-start: 12px;
  --inner-padding-end: 12px;
}

.seed-message {
  font-style: italic;
  color: var(--ion-color-medium);
  font-size: 0.8em;
}

.sheet-handle {
  width: 36px;
  height: 4px;
  border-radius: 2px;
  background: var(--ion-color-medium);
  margin: 10px auto 6px;
}

.seed-list {
  overflow-y: auto;
  flex: 1;
}

.empty-state {
  display: flex;
  align-items: center;
  justify-content: center;
  height: 120px;
  color: var(--ion-color-medium);
}

.seed-item {
  --padding-start: 12px;
  --inner-padding-end: 12px;
}

.seed-message {
  font-style: italic;
  color: var(--ion-color-medium);
  font-size: 0.8em;
}
</style>