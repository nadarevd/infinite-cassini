<template>
  <ion-header>
    <ion-toolbar>
      <ion-title>Your Garden</ion-title>
      <ion-buttons slot="end">
        <ion-button @click="dismiss">Close</ion-button>
      </ion-buttons>
    </ion-toolbar>
    <ion-toolbar>
      <ion-segment :value="selectedSegment.value" @ionChange="handleSegmentChange">
        <ion-segment-button value="collected">
          <ion-label>Seeds Collected</ion-label>
        </ion-segment-button>
        <ion-segment-button value="dropped">
          <ion-label>Seeds Dropped</ion-label>
        </ion-segment-button>
      </ion-segment>
    </ion-toolbar>
  </ion-header>
  <ion-content class="ion-padding">
    <div v-if="seeds.value.length === 0" class="empty-state">
      <p>{{ selectedSegment.value === 'collected' ? 'No seeds collected yet' : 'No seeds dropped yet' }}</p>
    </div>
    <ion-list v-else>
      <ion-item v-for="seed in seeds.value" :key="seed.id">
        <ion-thumbnail slot="start">
          <img :src="seed.album_art_url" :alt="seed.track_name" />
        </ion-thumbnail>
        <ion-label>
          <h2>{{ seed.track_name }}</h2>
          <p>{{ seed.artist_name }}</p>
          <p v-if="seed.message" class="seed-message">{{ seed.message }}</p>
          <p class="seed-date">{{ formatDate(seed.created_at) }}</p>
        </ion-label>
      </ion-item>
    </ion-list>
  </ion-content>
</template>

<script setup lang="ts">
import { 
  IonHeader, 
  IonToolbar, 
  IonTitle, 
  IonContent, 
  IonButtons, 
  IonButton, 
  IonSegment,
  IonSegmentButton,
  IonLabel,
  IonList,
  IonItem,
  IonThumbnail,
  modalController 
} from '@ionic/vue';
import type { ComputedRef, Ref } from 'vue';
import type { Seed } from '@/stores/seeds';

interface Props {
  seeds: ComputedRef<Seed[]>;
  selectedSegment: Ref<'collected' | 'dropped'>;
  onSegmentChange: (value: 'collected' | 'dropped') => void;
}

const props = defineProps<Props>();

const dismiss = () => {
  modalController.dismiss();
};

const handleSegmentChange = (e: CustomEvent) => {
  props.onSegmentChange(e.detail.value);
};

const formatDate = (dateString: string) => {
  const date = new Date(dateString);
  return date.toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric' });
};
</script>

<style scoped>
ion-content {
  --background: var(--ion-background-color);
}

.empty-state {
  display: flex;
  align-items: center;
  justify-content: center;
  height: 200px;
  color: var(--ion-color-medium);
}

.seed-message {
  font-style: italic;
  color: var(--ion-color-medium);
  margin-top: 4px;
}

.seed-date {
  font-size: 0.85em;
  color: var(--ion-color-medium);
  margin-top: 4px;
}
</style>
