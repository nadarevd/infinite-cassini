<template>
  <ion-page>
    <ion-content :fullscreen="true">
      <div id="map" class="map-container"></div>
      
      <!-- Overlay Controls -->
      <ProfileAvatar />
      <div class="map-overlay">
        <ion-fab vertical="bottom" horizontal="end" slot="fixed">
          <ion-fab-button @click="openDropModal" color="primary" class="ion-margin-bottom">
            <ion-icon :icon="add"></ion-icon>
          </ion-fab-button>
          <ion-fab-button @click="seedStore.mockSeedData()" color="warning">
            <ion-icon :icon="flaskOutline"></ion-icon>
          </ion-fab-button>
          <ion-fab-button @click="mapStore.centerOnUser()" color="light">
            <ion-icon :icon="locate"></ion-icon>
          </ion-fab-button>
        </ion-fab>
      </div>
    </ion-content>
  </ion-page>
</template>

<script setup lang="ts">
import { IonPage, IonContent, IonFab, IonFabButton, IonIcon, onIonViewDidEnter, modalController } from '@ionic/vue';
import { locate, add, flaskOutline } from 'ionicons/icons';
import { getCurrentInstance, onMounted, watch } from 'vue';
import ProfileAvatar from '@/components/ProfileAvatar.vue';
import DropSeedModal from '@/components/DropSeedModal.vue';
import { useMapStore } from '@/stores/map';
import { useSeedStore } from '@/stores/seeds';
import { createSeedPopup } from '@/composables/useMapPopup';

const mapStore = useMapStore();
const seedStore = useSeedStore();
const instance = getCurrentInstance();

// Initialize map + load seeds on mount
onMounted(async () => {
  await mapStore.initMap('map', instance?.appContext);

  // Set the interaction for when an individual seed marker is clicked
  mapStore.setOnPointClick((props, lngLat) => {
    const { popup } = createSeedPopup(props, instance?.appContext);
    popup.setLngLat(lngLat).addTo(mapStore.instance!);
  });

  // Initial load
  await seedStore.loadNearbySeeds(true);
});

// Use the continuous tracking of userLocation to fetch seeds if we move > 15m
watch(() => mapStore.userLocation, () => {
  seedStore.loadNearbySeeds();
});

// Resize map when Ionic tab becomes visible
onIonViewDidEnter(() => {
  mapStore.resize();
});

// Open the Drop Seed modal
const openDropModal = async () => {
  const modal = await modalController.create({
    component: DropSeedModal,
  });

  modal.present();

  const { data, role } = await modal.onWillDismiss();

  if (role === 'confirm' && data) {
    await seedStore.dropSeed(data);
  }
};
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
