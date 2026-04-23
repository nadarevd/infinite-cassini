<template>
  <ion-list class="bg-transparent mb-0 pb-0">
    <ion-item 
      v-for="track in tracks" 
      :key="track.id" 
      button 
      @click="handleSelect(track)"
      lines="full"
      color="transparent"
    >
      <ion-thumbnail slot="start" class="w-12 h-12 rounded-ss overflow-hidden">
        <img :src="track.album?.images[0]?.url" class="object-cover w-full h-full" />
      </ion-thumbnail>
      <ion-label class="ml-2 gap-0.5 flex flex-col justify-center">
        <h2 class="text-white font-semibold text-sm">{{ track.name }}</h2>
        <p class="text-ss-text2 text-xs">{{ track.artists[0]?.name }}</p>
      </ion-label>
    </ion-item>
  </ion-list>
</template>

<script setup lang="ts">
import { IonList, IonItem, IonThumbnail, IonLabel } from '@ionic/vue';

const props = defineProps<{
  tracks: any[];
}>();

const emit = defineEmits<{
  (e: 'select', track: any): void;
}>();

const handleSelect = (track: any) => {
  emit('select', track);
};
</script>
