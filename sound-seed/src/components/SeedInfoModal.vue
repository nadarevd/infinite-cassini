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
        <div class="flex flex-col items-center w-1/3 border-r border-gray-700">
          <span class="text-gray-500 text-xs uppercase tracking-wider mb-1">Dropped</span>
          <span class="text-gray-300 font-medium text-sm">{{ timeAgo(props.seed.created_at) }}</span>
        </div>
        <div class="flex flex-col items-center w-1/3 border-r border-gray-700">
          <span class="text-gray-500 text-xs uppercase tracking-wider mb-1">Pick ups</span>
          <span class="text-[#1DB954] font-bold text-lg">{{ props.seed.pick_ups || 0 }}</span>
        </div>
        <div class="flex flex-col items-center w-1/3">
          <span class="text-gray-500 text-xs uppercase tracking-wider mb-1">Expires</span>
          <span class="font-medium text-sm" :class="isExpiringSoon ? 'text-red-400' : 'text-gray-300'">{{ timeUntil(props.seed.expires_at) }}</span>
        </div>
      </div>
      
      <!-- Action Button -->
      <button
        @click="handleCollect"
        :disabled="collecting || collected"
        class="w-full mt-6 font-bold text-base py-3.5 rounded-ss transition-all active:scale-[0.98]"
        :class="collected
          ? 'bg-ss-surface2 text-ss-text3 border border-ss-border'
          : 'bg-ss-green text-black'"
      >
        {{ collected ? 'Collected ✓' : collecting ? 'Collecting...' : 'Collect Seed' }}
      </button>
    </div>
  </ion-content>
</template>

<script setup lang="ts">
import { IonHeader, IonToolbar, IonButtons, IonButton, IonIcon, IonContent, modalController, toastController } from '@ionic/vue';
import { close } from 'ionicons/icons';
import { ref, computed } from 'vue';
import { useSeedStore } from '@/stores/seeds';

const props = defineProps<{
  seed: any;
}>();

const seedStore = useSeedStore();
const collecting = ref(false);
const collected = ref(false);

const isExpiringSoon = computed(() => {
  if (!props.seed.expires_at) return false;
  const hoursLeft = (new Date(props.seed.expires_at).getTime() - Date.now()) / (1000 * 60 * 60);
  return hoursLeft < 24;
});

const timeAgo = (dateStr: string) => {
  if (!dateStr) return '—';
  const diff = Date.now() - new Date(dateStr).getTime();
  const mins = Math.floor(diff / 60000);
  if (mins < 1) return 'Just now';
  if (mins < 60) return `${mins}m ago`;
  const hours = Math.floor(mins / 60);
  if (hours < 24) return `${hours}h ago`;
  const days = Math.floor(hours / 24);
  return `${days}d ago`;
};

const timeUntil = (dateStr: string) => {
  if (!dateStr) return '—';
  const diff = new Date(dateStr).getTime() - Date.now();
  if (diff <= 0) return 'Expired';
  const hours = Math.floor(diff / (1000 * 60 * 60));
  if (hours < 1) return '<1h left';
  if (hours < 24) return `${hours}h left`;
  const days = Math.floor(hours / 24);
  return `${days}d left`;
};

const dismiss = () => {
  modalController.dismiss();
};

const handleCollect = async () => {
  collecting.value = true;

  const result = await seedStore.collectSeed(props.seed.id);

  collecting.value = false;

  if (result === 'collected') {
    collected.value = true;
    const toast = await toastController.create({
      message: `Added "${props.seed.track_name}" to your collection!`,
      duration: 2000,
      color: 'success',
      position: 'top',
    });
    toast.present();
  } else if (result === 'already') {
    collected.value = true;
    const toast = await toastController.create({
      message: 'You already collected this seed.',
      duration: 2000,
      color: 'warning',
      position: 'top',
    });
    toast.present();
  } else {
    const toast = await toastController.create({
      message: 'Failed to collect seed. Try again.',
      duration: 2000,
      color: 'danger',
      position: 'top',
    });
    toast.present();
  }
};
</script>

<style scoped>
ion-content {
  --background: var(--ss-surface-1);
}
</style>
