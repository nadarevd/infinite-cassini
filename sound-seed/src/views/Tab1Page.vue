<template>
  <ion-page>
    <ion-content :fullscreen="true">
      <div id="map" class="map-container"></div>

      <!-- Overlay Controls -->
      <Searchbar />
      <div class="map-overlay">
        <div class="flex flex-col items-center gap-3">
          <ion-fab-button size="small" @click="mapStore.startSimulation()" :color="mapStore.isSimulating ? 'warning' : 'medium'">
            <ion-icon :icon="flaskOutline"></ion-icon>
          </ion-fab-button>
          <ion-fab-button size="small" @click="mapStore.centerOnUser()" :color="mapStore.isTrackingUser ? 'primary' : 'light'">
            <ion-icon :icon="locate"></ion-icon>
          </ion-fab-button>
        </div>
      </div>
    </ion-content>
  </ion-page>
</template>

<script setup lang="ts">
import { IonPage, IonContent, IonFabButton, IonIcon, modalController, onIonViewDidEnter } from '@ionic/vue';
import { locate, flaskOutline } from 'ionicons/icons';
import { getCurrentInstance, onActivated, onMounted, onUnmounted, watch } from 'vue';
import ProfileAvatar from '@/components/ProfileAvatar.vue';
import { useMapStore } from '@/stores/map';
import { useSeedStore } from '@/stores/seeds';
import Searchbar from '@/components/Searchbar.vue';

import SeedInfoModal from '@/components/SeedInfoModal.vue';

const mapStore = useMapStore();
const seedStore = useSeedStore();
const instance = getCurrentInstance();
let mapResizeObserver: ResizeObserver | null = null;
let resizeTimeoutA: number | null = null;
let resizeTimeoutB: number | null = null;

const queueMapResize = () => {
  mapStore.resize();

  // Route transitions and modal dismiss animations can settle a frame later.
  if (resizeTimeoutA) window.clearTimeout(resizeTimeoutA);
  if (resizeTimeoutB) window.clearTimeout(resizeTimeoutB);

  resizeTimeoutA = window.setTimeout(() => mapStore.resize(), 80);
  resizeTimeoutB = window.setTimeout(() => mapStore.resize(), 260);
};

// Initialize map + load seeds on mount
onMounted(async () => {
  await mapStore.initMap('map', instance?.appContext);
  queueMapResize();

  const mapElement = document.getElementById('map');
  if (mapElement && typeof ResizeObserver !== 'undefined') {
    mapResizeObserver = new ResizeObserver(() => {
      queueMapResize();
    });
    mapResizeObserver.observe(mapElement);
  }

  // Initial load
  await seedStore.loadNearbySeeds(true);

  // Handle seed marker clicks
  mapStore.setOnPointClick(async (props, lngLat) => {
    const modal = await modalController.create({
      component: SeedInfoModal,
      componentProps: { seed: props },
      initialBreakpoint: 0.54,
      breakpoints: [0, 0.54, 0.94],
      expandToScroll: false,
    });
    modal.present();
  });
});

// Use the continuous tracking of userLocation to fetch seeds if we move > 15m
watch(() => mapStore.userLocation, () => {
  seedStore.loadNearbySeeds();
  seedStore.autoCollectNearbySeeds();
});

onActivated(() => {
  queueMapResize();
});

onIonViewDidEnter(() => {
  queueMapResize();
});

onUnmounted(() => {
  mapResizeObserver?.disconnect();
  mapResizeObserver = null;

  if (resizeTimeoutA) {
    window.clearTimeout(resizeTimeoutA);
    resizeTimeoutA = null;
  }

  if (resizeTimeoutB) {
    window.clearTimeout(resizeTimeoutB);
    resizeTimeoutB = null;
  }
});


</script>

<style scoped>
.map-container {
  width: 100%;
  height: 100%;
}

.map-overlay {
  position: absolute;
  bottom: 80px;
  right: 20px;
  z-index: 1000;
}

/* Fix Mapbox Popup text color for dark mode */
:deep(.mapboxgl-popup-content) {
  color: #333;
  border-radius: 8px;
  padding: 0;
  background: transparent;
}
:deep(.mapboxgl-popup-close-button) {
  display: none;
}

:deep(.mapboxgl-popup-tip) {
  border-top-color: #00000083;
  border-bottom: -1px !important;
}

/* User Location Ping Animation */
:deep(.user-location-container) {
    width: 20px;
    height: 20px;
    display: flex;
    align-items: center;
    justify-content: center;
}

:deep(.user-location-dot) {
    width: 12px;
    height: 12px;
    background-color: #007AFF; /* Apple Blue */
    border: 2px solid white;
    border-radius: 50%;
    z-index: 2;
    box-shadow: 0 0 5px rgba(0,0,0,0.3);
}

:deep(.user-location-ping) {
    position: absolute;
    width: 20px;
    height: 20px;
    background-color: rgba(0, 122, 255, 0.4);
    border-radius: 50%;
    animation: ping 2s infinite;
    z-index: 1;
}

@keyframes ping {
    0% {
        transform: scale(1);
        opacity: 0.8;
    }
    100% {
        transform: scale(3.5);
        opacity: 0;
    }
}
</style>
