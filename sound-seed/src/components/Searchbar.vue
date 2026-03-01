<template>
    <div class=" ">
      <div class="absolute top-0 z-[1000] w-full p-4 cursor-pointer flex gap-2 align-middle items-center">
        <ion-searchbar 
          show-cancel-button="focus" 
          placeholder="Search a song to drop..."
          class="custom-searchbar flex-1 h-full"
          @ionInput="handleSearch" 
          @ionClear="clearSearch"
          :debounce="1000"
        >
        </ion-searchbar>

        <div class="profile-avatar cursor-pointer" @click="openProfile">
          <div class="w-12 h-12 rounded-full overflow-hidden shadow-lg bg-gray-800">
              <img v-if="user?.user_metadata?.avatar_url" :src="user.user_metadata.avatar_url" alt="Profile" class="w-full h-full object-cover" />
              <div v-else class="w-full h-full flex items-center justify-center text-white">
                  <ion-icon :icon="person" />
              </div>
          </div>
        </div>
      </div>
      <div v-if="tracks.length" class="absolute top-20 left-4 right-4 z-[1000] bg-[#121212]/95 backdrop-blur-xl rounded-2xl max-h-[70vh] overflow-y-auto border border-gray-800 shadow-2xl">
         <BaseItemList :tracks="tracks" @select="handleSelectTrack" />
      </div>
    </div>
</template>

<script setup lang="ts">
import { useAuthStore } from '@/stores/auth';
import { useSeedStore } from '@/stores/seeds';
import { storeToRefs } from 'pinia';
import { modalController, IonIcon, IonSearchbar, toastController } from '@ionic/vue';
import { person } from 'ionicons/icons'; 
import ProfileModal from './ProfileModal.vue';
import DropSeedModal from './DropSeedModal.vue';
import BaseItemList from './BaseItemList.vue';
import { ref } from 'vue';
import { useRouter } from 'vue-router';
import { searchTracks } from '@/services/spotify';

const authStore = useAuthStore();
const seedStore = useSeedStore();
const router = useRouter();
const { user } = storeToRefs(authStore);

const tracks = ref<any[]>([]);

const openProfile = async () => {
    const modal = await modalController.create({
        component: ProfileModal,
        initialBreakpoint: 0.5,
        breakpoints: [0, 0.5, 0.75],
    });
    modal.present();
};

const handleSearch = async (event: CustomEvent) => {
  const query = event.detail.value;
  if (query && query.length > 1) {
    try {
      tracks.value = await searchTracks(query);
    } catch (e: any) {
      console.error(e);
      if (e.message === 'SPOTIFY_AUTH_EXPIRED') {
        const toast = await toastController.create({
          message: 'Spotify session expired. Please log in again.',
          duration: 3000,
          color: 'danger',
          position: 'top'
        });
        await toast.present();
        await authStore.signOut();
        router.push('/login');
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
  height: 50px;
  padding: 0;
  background: rgba(var(--ion-text-color-rgb), 0.37);
}

ion-backdrop {
    background: var(--ion-color-dark);
    opacity: 0.3;
    height: 100vh;
  }

</style>