<template>
  <ion-header>
    <ion-toolbar>
      <ion-title>Drop a Seed</ion-title>
      <ion-buttons slot="end">
        <ion-button @click="dismiss">Cancel</ion-button>
      </ion-buttons>
    </ion-toolbar>
  </ion-header>
  <ion-content class="ion-padding">
    <div class="flex flex-col items-center mt-4 mb-6">
      <img :src="props.track.album.images[0]?.url" class="w-32 h-32 rounded-lg shadow-lg mb-4" />
      <h2 class="text-2xl font-bold text-white text-center">{{ props.track.name }}</h2>
      <p class="text-gray-400 text-lg text-center">{{ props.track.artists[0]?.name }}</p>
    </div>

    <ion-item class="rounded-xl mt-4 mb-8">
      <ion-label position="stacked" color="medium">Leave a message</ion-label>
      <ion-textarea 
        v-model="message" 
        placeholder="Why are you dropping this here?" 
        :rows="3" 
        class="mt-2 text-white"
      ></ion-textarea>
    </ion-item>

    <ion-button expand="block" shape="round" color="primary" class="font-bold text-lg h-14" @click="confirmDrop">
      Plant Seed Here
    </ion-button>
  </ion-content>
</template>

<script setup lang="ts">
import { IonHeader, IonToolbar, IonTitle, IonButtons, IonButton, IonContent, IonItem, IonLabel, IonTextarea, modalController } from '@ionic/vue';
import { ref } from 'vue';

const props = defineProps<{
  track: any;
}>();

const message = ref('');

const dismiss = () => modalController.dismiss();

const confirmDrop = () => {
  modalController.dismiss({ track: props.track, message: message.value }, 'confirm');
};
</script>
