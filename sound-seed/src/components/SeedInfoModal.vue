<template>
  <ion-header class="ion-no-border">
    <ion-toolbar color="transparent" class="absolute top-0 w-full z-10">
      <ion-buttons slot="end">
        <ion-button @click="dismiss" class="bg-black/50 rounded-full w-10 h-10 right-2 relative">
          <ion-icon :icon="close" color="light"></ion-icon>
        </ion-button>
      </ion-buttons>
    </ion-toolbar>
  </ion-header>

  <ion-content class="ion-padding custom-scroll" :fullscreen="true">
    <div class="flex flex-col items-center mt-6">
      <!-- Album Image -->
      <div class="relative w-48 h-48 rounded-xl shadow-2xl overflow-hidden mb-6">
        <img :src="props.seed.album_art_url" class="absolute w-full h-full object-cover" />
      </div>

      <!-- Track Info -->
      <h1 class="text-3xl font-bold text-center text-white mb-2 tracking-tight">{{ props.seed.track_name }}</h1>
      <h2 class="text-xl text-gray-400 text-center mb-6">{{ props.seed.artist_name }}</h2>

      <!-- Message Bubble -->
      <div v-if="props.seed.message" class="bg-gray-800/60 rounded-2xl p-4 mb-6 relative w-full border border-gray-700">
        <p class="text-gray-200 text-lg italic text-center">"{{ props.seed.message }}"</p>
      </div>

      <!-- Stats Area -->
      <div class="w-full bg-gray-900/50 rounded-xl p-4 flex justify-between items-center mt-2 border border-gray-800">
        <div class="flex flex-col items-center w-1/2 border-r border-gray-700">
          <span class="text-gray-500 text-xs uppercase tracking-wider mb-1">Dropped</span>
          <span class="text-gray-300 font-medium">Just now</span>
        </div>
        <div class="flex flex-col items-center w-1/2">
          <span class="text-gray-500 text-xs uppercase tracking-wider mb-1">Pick ups</span>
          <span class="text-[#1DB954] font-bold text-lg">{{ props.seed.pick_ups || 0 }}</span>
        </div>
      </div>
      
      <!-- Action Button -->
      <button class="w-full mt-8 bg-[#1DB954] text-black font-bold text-lg py-4 rounded-full transition-transform active:scale-95 shadow-[0_0_15px_rgba(29,185,84,0.4)]">
        Collect Seed
      </button>
    </div>
  </ion-content>
</template>

<script setup lang="ts">
import { IonHeader, IonToolbar, IonButtons, IonButton, IonIcon, IonContent, modalController } from '@ionic/vue';
import { close } from 'ionicons/icons';

const props = defineProps<{
  seed: any;
}>();

const dismiss = () => {
  modalController.dismiss();
};
</script>

<style scoped>
ion-content {
  --background: #121212;
}
</style>
