<template>
    <div class=" ">
      <div class="absolute top-0 z-[1000] w-full p-4 cursor-pointer flex gap-2 align-middle items-center">
        <ion-searchbar 
          show-cancel-button="focus" 
          placeholder="Search for a song..."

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
      <ion-list class="fixed top-20 w-full">
        <ion-item v-for="result in tracks" :key="result.id">
          <ion-label class="gap-0 justify-start">
            <h2>{{ result.name }}</h2>
            <p>{{ result.artists[0].name }}</p>
           </ion-label>
           <ion-label slot="start">
            <img :src="result.album.images[0]?.url" class="w-12 h-12 object-cover rounded" />
          </ion-label>
          <!-- <ion-label>{{ result.name }}</ion-label> -->
        </ion-item>
      </ion-list>
    </div>
</template>

<script setup lang="ts">
import { useAuthStore } from '@/stores/auth';
import { storeToRefs } from 'pinia';
import { modalController, IonIcon, IonSearchbar, IonList, IonItem, IonLabel } from '@ionic/vue';
import { person } from 'ionicons/icons'; // Ensure this icon is imported
import ProfileModal from './ProfileModal.vue';
import { ref } from 'vue';
import { searchTracks } from '@/services/spotify';

const authStore = useAuthStore();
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
  console.log(event.detail.value)
  const query = event.detail.value
  if (query && query.length > 1) {
    try {
      tracks.value = await searchTracks(query);
      console.log(tracks.value)
    } catch (e) {
      console.error(e);
    }
  }
}

const clearSearch = () => {
  tracks.value = [];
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