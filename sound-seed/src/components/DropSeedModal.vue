<template>
  <ion-header class="ion-no-border">
    <ion-toolbar>
      <ion-title>Drop a Seed</ion-title>
      <ion-buttons slot="end">
        <ion-button @click="dismiss" class="text-ss-text2">Cancel</ion-button>
      </ion-buttons>
    </ion-toolbar>
  </ion-header>
  <ion-content class="ion-padding">
    <div class="flex flex-col items-center mt-4 mb-5">
      <img :src="props.track.album.images[0]?.url" class="w-28 h-28 rounded-ss border border-ss-border mb-4" />
      <h2 class="text-xl font-extrabold text-white text-center">{{ props.track.name }}</h2>
      <p class="text-ss-text2 text-sm text-center">{{ props.track.artists[0]?.name }}</p>
    </div>

    <div class="bg-ss-surface1 border border-ss-border rounded-ss p-3 mb-6">
      <label class="text-ss-text3 text-xs uppercase tracking-wider block mb-2">Leave a message</label>
      <textarea
        v-model="message"
        placeholder="Why are you dropping this here?"
        rows="3"
        class="w-full bg-transparent text-white text-sm placeholder-ss-text3 outline-none resize-none"
      ></textarea>
    </div>

    <button @click="confirmDrop" class="w-full bg-ss-green text-black font-bold text-base py-3.5 rounded-ss active:scale-[0.98] transition-transform">
      Plant Seed Here
    </button>
  </ion-content>
</template>

<script setup lang="ts">
import { IonHeader, IonToolbar, IonTitle, IonButtons, IonButton, IonContent, modalController } from '@ionic/vue';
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
