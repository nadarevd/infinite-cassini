<template>
  <ion-list class="bg-transparent mb-0 pb-0">
    <ion-item 
      v-for="track in tracks" 
      :key="track.id" 
      button 
      @click="handleSelect(track)"
      class="hover:bg-gray-800/50 transition-colors"
      lines="full"
      color="transparent"
    >
      <ion-thumbnail slot="start" class="w-14 h-14 rounded overflow-hidden shadow-md">
        <img :src="track.album?.images[0]?.url" class="object-cover w-full h-full" />
      </ion-thumbnail>
      <ion-label class="ml-2 gap-1 flex flex-col justify-center">
        <h2 class="text-white font-semibold text-lg">{{ track.name }}</h2>
        <p class="text-gray-400 text-sm">{{ track.artists[0]?.name }}</p>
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
