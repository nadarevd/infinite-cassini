<template>
  <ion-page>
    <ion-content :fullscreen="true">
      <div id="map" class="map-container"></div>
      
      <!-- Overlay Controls -->
      <ProfileAvatar />
      <div class="map-overlay">
        <ion-fab vertical="bottom" horizontal="end" slot="fixed">
          <ion-fab-button @click="openDropModal" color="primary" class="ion-margin-bottom hover:opacity-80 transition-opacity">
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
import { createVNode, getCurrentInstance, onMounted, ref, render } from 'vue';
import { useLocation } from '@/composables/useLocation';
import ProfileAvatar from '@/components/ProfileAvatar.vue';
import DropSeedModal from '@/components/DropSeedModal.vue';
import BaseSeedPopup from '@/components/BaseSeedPopup.vue';
import { supabase } from '@/supabase';


const { getCurrentPosition } = useLocation();
const map = ref<mapboxgl.Map | null>(null);
const instance = getCurrentInstance();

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
    // pitch: 45, // 3D effect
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

const createSeedPopupComponent = (seedData: any) => {
  const container = document.createElement('div');
  const mountEl = document.createElement('div');
  container.appendChild(mountEl);
  const vnode = createVNode(BaseSeedPopup, {
    trackName: seedData.track_name,
    artistName: seedData.artist_name,
    albumArtUrl: seedData.album_art_url,
    message: seedData.message,
    seedId: seedData.id,
    onCollect: (seedId: string | undefined) => {
      console.log('Collecting seed:', seedId);
      // TODO: Implement collect logic
    }
  });

  if (instance) {
    vnode.appContext = instance.appContext;
  }

  const renderPopup = () => render(vnode, mountEl);

  return { element: container, renderPopup, cleanup: () => render(null, mountEl) };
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
      const { element, renderPopup, cleanup } = createSeedPopupComponent({
        track_name: track.name,
        artist_name: track.artists[0].name,
        album_art_url: track.album.images[0]?.url,
        message: 'Check this out!'
      });
      
      const popup = new mapboxgl.Popup({ offset: 25 })
        .setDOMContent(element);

      popup.on('open', renderPopup);
      popup.on('close', cleanup);

      renderPopup();
      
      new mapboxgl.Marker({ color: '#ff0000' })
        .setLngLat([location.longitude, location.latitude])
        .setPopup(popup)
        .addTo(map.value);
    }
  }
};


const displayMarker = (seedData: any, index: number) => {
  const el = document.createElement('div');
  el.id = `marker-${index}`;
  el.className = 'marker';
  el.style.backgroundImage = `url(${seedData.album_art_url})`;
  el.style.width = '40px';
  el.style.height = '40px';
  el.style.backgroundSize = 'cover';
  el.style.borderRadius = '4px';
  el.style.border = '2px solid #fff';
  el.style.padding = '2px';

  const marker = new mapboxgl.Marker({ element: el, anchor: 'bottom' })
    .setLngLat(seedData.location.coordinates)
    .addTo(map.value!);
}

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
        data.forEach((seedData: any, index: number) => {
            displayMarker(seedData, index);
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
  bottom: 80px; /* Increased to clear tab bar */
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
</style>
