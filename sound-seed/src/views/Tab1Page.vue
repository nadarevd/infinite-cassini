<template>
  <ion-page>
    <ion-content :fullscreen="true">
      <div id="map" class="map-container"></div>
      
      <!-- Overlay Controls -->
      <div class="map-overlay">
        <ion-fab vertical="bottom" horizontal="end" slot="fixed">
          <ion-fab-button @click="openDropModal" color="primary" class="ion-margin-bottom">
            <ion-icon :icon="add"></ion-icon>
          </ion-fab-button>
          <ion-fab-button @click="centerMap" color="light">
            <ion-icon :icon="locate"></ion-icon>
          </ion-fab-button>
        </ion-fab>
      </div>
    </ion-content>
  </ion-page>
</template>

<script setup lang="ts">
import { IonPage, IonContent, IonFab, IonFabButton, IonIcon, onIonViewDidEnter, modalController } from '@ionic/vue';
import { locate, add } from 'ionicons/icons';
import mapboxgl from 'mapbox-gl';
import 'mapbox-gl/dist/mapbox-gl.css';
import { onMounted, ref } from 'vue';
import { useLocation } from '@/composables/useLocation';
import DropSeedModal from '@/components/DropSeedModal.vue';
import { supabase } from '@/supabase';


const { getCurrentPosition } = useLocation();
const map = ref<mapboxgl.Map | null>(null);

// Initialize Map
const initMap = async () => {
  const location = await getCurrentPosition();
  // Default to a fallback if location fails (e.g., Toronto)
  const initialCenter = location 
    ? [location.longitude, location.latitude] as [number, number]
    : [-79.3832, 43.6532]; // Toronto

  mapboxgl.accessToken = import.meta.env.VITE_MAPBOX_TOKEN;
  
  map.value = new mapboxgl.Map({
    container: 'map',
    style: 'mapbox://styles/quadralift/cme4nh21m01md01qp9u63bp9e', // Dark mode for "premium" feel
    center: initialCenter,
    zoom: 15,
    pitch: 45, // 3D effect
  });

  // Add User Location Marker
  if (location) {
    new mapboxgl.Marker({ color: '#1db954' }) // Spotify Green
      .setLngLat(initialCenter)
      .addTo(map.value);
  }

  map.value.on('load', () => {
      loadSeeds();
  });

};

const centerMap = async () => {
  const location = await getCurrentPosition();
  if (location && map.value) {
    map.value.flyTo({
      center: [location.longitude, location.latitude],
      zoom: 16,
      essential: true
    });
  }
};

const openDropModal = async () => {
  const modal = await modalController.create({
    component: DropSeedModal,
  });

  modal.present();

  const { data, role } = await modal.onWillDismiss();

  if (role === 'confirm' && data) {
    await dropSeed(data);
  }
};

const dropSeed = async (track: any) => {
  const location = await getCurrentPosition();
  if (!location) return; // Handle error

  const { error } = await supabase.from('seeds').insert({
    user_id: (await supabase.auth.getUser()).data.user?.id,
    spotify_track_id: track.id,
    track_name: track.name,
    artist_name: track.artists[0].name,
    album_art_url: track.album.images[0]?.url,
    location: `POINT(${location.longitude} ${location.latitude})`, // PostGIS format
    message: 'Check this out!',
  });

  if (error) {
    console.error('Error dropping seed:', error);
  } else {
    // Add marker to map immediately
    if (map.value) {
       new mapboxgl.Marker({ color: '#ff0000' }) // Red for Seed
        .setLngLat([location.longitude, location.latitude])
        .setPopup(new mapboxgl.Popup().setHTML(`<b>${track.name}</b><br>${track.artists[0].name}`))
        .addTo(map.value);
    }
  }
};

const loadSeeds = async () => {
    const location = await getCurrentPosition();
    if (!location) return;

    // Use specific RPC call for geospatial query
    const { data, error } = await supabase.rpc('nearby_seeds', {
        lat: location.latitude,
        long: location.longitude,
        radius_meters: 5000 // 5km radius
    });

    if (error) {
        console.error('Error fetching seeds:', error);
        return;
    }

    if (data && map.value) {
        data.forEach((seed: any) => {
            // Check if marker already exists? For now just add
             new mapboxgl.Marker({ color: '#ff0000' }) 
                .setLngLat(seed.location.coordinates) // PostGIS returns coordinates array [long, lat]
                // TO DO: Customize Popup Using Custom Vue Component
                .setPopup(new mapboxgl.Popup().setHTML(`<b>${seed.track_name}</b><br>${seed.artist_name}`))
                .addTo(map.value!);
        });
    }
};

onMounted(() => {
  initMap();
});

// Ionic View Lifecycle hooks to handle map resizing if needed
onIonViewDidEnter(() => {
  map.value?.resize();
});
</script>

<style scoped>
.map-container {
  width: 100%;
  height: 100%;
}

.map-overlay {
  position: absolute;
  bottom: 20px;
  right: 20px;
  z-index: 1000;
}

/* Fix Mapbox Popup text color for dark mode */
:deep(.mapboxgl-popup-content) {
  color: #333;
  padding: 10px;
  border-radius: 8px;
}
:deep(.mapboxgl-popup-close-button) {
  color: #333;
}
</style>
