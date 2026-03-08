<template>
  <ion-page>
    <ion-content :fullscreen="true">
      <div id="full-map" class="map-container"></div>
    </ion-content>
  </ion-page>
</template>

<script setup lang="ts">
import { IonPage, IonContent, onIonViewDidEnter, onIonViewWillLeave, modalController } from '@ionic/vue';
import { ref, onMounted, onUnmounted, computed } from 'vue';
import mapboxgl from 'mapbox-gl';
import 'mapbox-gl/dist/mapbox-gl.css';
import { useSeedStore } from '@/stores/seeds';
import { useLocation } from '@/composables/useLocation';
import CollectedSeedsSheet from '@/components/CollectedSeedsSheet.vue';

const seedStore = useSeedStore();
const { getCurrentPosition } = useLocation();
const map = ref<mapboxgl.Map | null>(null);
const isInitialized = ref(false);
const selectedSegment = ref<'collected' | 'dropped'>('collected');

const filteredSeeds = computed(() => {
  if (selectedSegment.value === 'collected') {
    return seedStore.gardenSeeds.filter(s => s.is_collected);
  }
  return seedStore.gardenSeeds.filter(s => s.is_placed);
});

const initMap = async () => {
  if (isInitialized.value) return;

  const location = await getCurrentPosition();
  const initialCenter: [number, number] = location
    ? [location.longitude, location.latitude]
    : [-79.3832, 43.6532];

  mapboxgl.accessToken = import.meta.env.VITE_MAPBOX_TOKEN;

  map.value = new mapboxgl.Map({
    container: 'full-map',
    style: 'mapbox://styles/quadralift/cme4nh21m01md01qp9u63bp9e',
    center: initialCenter,
    zoom: 2, // Smallest zoom level for global view
  });

  isInitialized.value = true;

  // TODO: Add collected seeds layer/markers here
};

const openCollectedSeedsSheet = async () => {
  const modal = await modalController.create({
    component: CollectedSeedsSheet,
    breakpoints: [0, 0.5, 0.75, 1],
    initialBreakpoint: 0.5,
    handleBehavior: 'cycle',
    componentProps: {
      seeds: filteredSeeds,
      selectedSegment: selectedSegment,
      onSegmentChange: (value: 'collected' | 'dropped') => {
        selectedSegment.value = value;
      }
    }
  });

  await modal.present();
};

onMounted(async () => {
  await initMap();
  await seedStore.fetchGardenSeeds();
});

onIonViewDidEnter(async () => {
  if (map.value) {
    map.value.resize();
  }
  
  // Open the sheet modal when entering the tab
  await openCollectedSeedsSheet();
});

onIonViewWillLeave(() => {
  // Dismiss any open modals when leaving the tab
  modalController.dismiss();
});

onUnmounted(() => {
  if (map.value) {
    map.value.remove();
  }
});
</script>

<style scoped>
.map-container {
  width: 100%;
  height: 100%;
}
</style>