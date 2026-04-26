<template>
  <div class="profile-avatar absolute top-16 right-4 z-[1000] cursor-pointer" @click="openProfile">
    <div class="w-10 h-10 rounded-full overflow-hidden border-2 border-white shadow-lg bg-gray-800">
        <img v-if="avatarUrl" :src="avatarUrl" alt="Profile" class="w-full h-full object-cover" />
        <div v-else class="w-full h-full flex items-center justify-center text-white text-xs font-bold">
            {{ initials }}
        </div>
    </div>
  </div>
</template>

<script setup lang="ts">
import { useAuthStore } from '@/stores/auth';
import { storeToRefs } from 'pinia';
import { computed } from 'vue';
import { modalController } from '@ionic/vue';
import ProfileModal from './ProfileModal.vue';

const authStore = useAuthStore();
const { avatarUrl, displayName } = storeToRefs(authStore);

const initials = computed(() => displayName.value
    .split(' ')
    .filter(Boolean)
    .slice(0, 2)
    .map((part: string) => part[0]?.toUpperCase())
    .join('') || 'SS');

const openProfile = async () => {
    const modal = await modalController.create({
        component: ProfileModal,
        initialBreakpoint: 0.5,
        breakpoints: [0, 0.5, 0.75],
    });
    modal.present();
};
</script>
