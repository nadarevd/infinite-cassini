<template>
  <ion-header>
    <ion-toolbar>
      <ion-title>Drop a Seed</ion-title>
      <ion-buttons slot="end">
        <ion-button @click="dismiss">Close</ion-button>
      </ion-buttons>
    </ion-toolbar>
  </ion-header>
  <ion-content class="ion-padding">
    <ion-searchbar 
      v-model="query" 
      @ionInput="handleSearch" 
      placeholder="Search for a song..."
      :debounce="500"
    >
    </ion-searchbar>
    
    <ion-list>
      <ion-item v-for="track in tracks" :key="track.id" button @click="selectTrack(track)">
        <ion-thumbnail slot="start">
          <img :src="track.album.images[0]?.url" />
        </ion-thumbnail>
        <ion-label>
          <h2>{{ track.name }}</h2>
          <p>{{ track.artists[0].name }}</p>
        </ion-label>
      </ion-item>
    </ion-list>
  </ion-content>
</template>

<script setup lang="ts">
import { IonHeader, IonToolbar, IonTitle, IonButtons, IonButton, IonContent, IonSearchbar, IonList, IonItem, IonThumbnail, IonLabel, modalController } from '@ionic/vue';
import { ref } from 'vue';
import { searchTracks } from '@/services/spotify';

const query = ref('');
const tracks = ref<any[]>([]);

const handleSearch = async (event: CustomEvent) => {
  const q = event.detail.value;
  if (q && q.length > 2) {
    try {
      tracks.value = await searchTracks(q);
    } catch (e) {
      console.error(e);
    }
  }
};

const dismiss = () => modalController.dismiss();

const selectTrack = (track: any) => {
  modalController.dismiss(track, 'confirm');
};
</script>
