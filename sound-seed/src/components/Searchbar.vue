<template>
    <div>
      <div class="absolute top-0 z-[1000] w-full p-3 flex gap-2 items-center">
        <ion-searchbar 
          show-cancel-button="focus" 
          placeholder="Search a song to drop..."
          class="custom-searchbar flex-1 h-full"
          @ionInput="handleSearch" 
          @ionClear="clearSearch"
          :debounce="1000"
        >
        </ion-searchbar>

        <div class="cursor-pointer" @click="openProfile">
          <div class="w-10 h-10 rounded-ss overflow-hidden border border-ss-border bg-ss-surface1">
            <img v-if="avatarUrl" :src="avatarUrl" alt="Profile" class="w-full h-full object-cover" />
              <div v-else class="w-full h-full flex items-center justify-center text-ss-text2">
                  <ion-icon :icon="person" />
              </div>
          </div>
        </div>
      </div>
      <div v-if="tracks.length" class="absolute top-16 left-3 right-3 z-[1000] bg-ss-surface1/95 backdrop-blur-xl rounded-ss max-h-[70vh] overflow-y-auto border border-ss-border">
         <BaseItemList :tracks="tracks" @select="handleSelectTrack" />
      </div>
    </div>
</template>

<script setup lang="ts">
import { useAuthStore } from '@/stores/auth';
import { useSeedStore } from '@/stores/seeds';
import { storeToRefs } from 'pinia';
import { IonIcon, IonSearchbar, toastController, modalController } from '@ionic/vue';
import { person } from 'ionicons/icons'; 
import DropSeedModal from './DropSeedModal.vue';
import BaseItemList from './BaseItemList.vue';
import { ref } from 'vue';
import { useRouter } from 'vue-router';
import { searchTracks } from '@/services/spotify';

const authStore = useAuthStore();
const seedStore = useSeedStore();
const router = useRouter();
const { avatarUrl } = storeToRefs(authStore);

const tracks = ref<any[]>([]);

const openProfile = () => {
    router.push('/tabs/profile');
};

const handleSearch = async (event: CustomEvent) => {
  const query = event.detail.value;
  if (query && query.length > 1) {
    try {
      tracks.value = await searchTracks(query);
    } catch (e: any) {
      console.error(e);
      if (e.message === 'SPOTIFY_AUTH_EXPIRED' || e.message === 'SPOTIFY_LINK_REQUIRED') {
        const toast = await toastController.create({
          message: e.message === 'SPOTIFY_LINK_REQUIRED'
            ? 'Connect Spotify in setup before searching for tracks.'
            : 'Spotify access needs attention. Reconnect Spotify to keep searching.',
          duration: 3000,
          color: 'warning',
          position: 'top'
        });
        await toast.present();
        router.push('/setup/spotify');
      }
    }
  } else {
    tracks.value = [];
  }
};

const clearSearch = () => {
  tracks.value = [];
  // Also clear the ionic searchbar value visually if we had access to the ref, but this is fine for ionClear.
};

const handleSelectTrack = async (track: any) => {
  const modal = await modalController.create({
    component: DropSeedModal,
    componentProps: { track },
    initialBreakpoint: 0.85,
    breakpoints: [0, 0.85, 1],
  });

  modal.present();

  const { data, role } = await modal.onWillDismiss();

  if (role === 'confirm' && data) {
    await seedStore.dropSeed(data.track, data.message);
    clearSearch();
    // In a real app we might want to clear the searchbar's visual string here too.
  }
};
</script>


<style scoped>
.custom-searchbar.searchbar-input-container {
  height: 44px;
  padding: 0;
}
</style>