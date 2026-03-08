<template>
  <div class="profile-avatar absolute top-16 right-4 z-[1000] cursor-pointer" @click="openProfile">
    <div class="w-10 h-10 rounded-full overflow-hidden border-2 border-white shadow-lg bg-gray-800">
        <img v-if="user?.user_metadata?.avatar_url" :src="user.user_metadata.avatar_url" alt="Profile" class="w-full h-full object-cover" />
        <div v-else class="w-full h-full flex items-center justify-center text-white">
            <ion-icon :icon="person" />
        </div>
    </div>
  </div>
</template>

<script setup lang="ts">
import { useAuthStore } from '@/stores/auth';
import { storeToRefs } from 'pinia';
import { modalController, IonIcon } from '@ionic/vue';
import { person } from 'ionicons/icons'; // Ensure this icon is imported
import ProfileModal from './ProfileModal.vue';

const authStore = useAuthStore();
const { user } = storeToRefs(authStore);

const openProfile = async () => {
    const modal = await modalController.create({
        component: ProfileModal,
        initialBreakpoint: 0.5,
        breakpoints: [0, 0.5, 0.75],
    });
    modal.present();
};
</script>
