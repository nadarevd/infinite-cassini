<template>
  <ion-header>
    <ion-toolbar>
      <ion-title>Profile</ion-title>
      <ion-buttons slot="end">
        <ion-button @click="dismiss">Close</ion-button>
      </ion-buttons>
    </ion-toolbar>
  </ion-header>
  <ion-content class="ion-padding">
    <div class="flex flex-col items-center mt-6">
        <div class="w-24 h-24 rounded-full overflow-hidden border-4 border-green-500 mb-4 shadow-xl">
             <img v-if="user?.user_metadata?.avatar_url" :src="user.user_metadata.avatar_url" alt="Profile" class="w-full h-full object-cover" />
        </div>
        <h2 class="text-2xl font-bold">{{ user?.user_metadata?.full_name || 'Music Explorer' }}</h2>
        <p class="text-gray-400">{{ user?.email }}</p>
    </div>

    <div class="stats-grid grid grid-cols-3 gap-3 mt-8">
        <div class="stat-card bg-gray-800 p-4 rounded-xl text-center">
            <h3 class="text-3xl font-bold text-blue-400">{{ stats.dropped }}</h3>
            <p class="text-xs text-gray-400 mt-1">Dropped</p>
        </div>
        <div class="stat-card bg-gray-800 p-4 rounded-xl text-center">
            <h3 class="text-3xl font-bold text-green-400">{{ stats.collected }}</h3>
            <p class="text-xs text-gray-400 mt-1">Collected</p>
        </div>
        <div class="stat-card bg-gray-800 p-4 rounded-xl text-center">
            <h3 class="text-3xl font-bold text-purple-400">{{ stats.totalPickups }}</h3>
            <p class="text-xs text-gray-400 mt-1">Your Seed Pickups</p>
        </div>
    </div>

    <div class="mt-12">
        <ion-button expand="block" color="danger" @click="handleLogout">
            Log Out
        </ion-button>
    </div>
  </ion-content>
</template>

<script setup lang="ts">
import { IonHeader, IonToolbar, IonTitle, IonButtons, IonButton, IonContent, modalController } from '@ionic/vue';
import { useAuthStore } from '@/stores/auth';
import { storeToRefs } from 'pinia';
import { useRouter } from 'vue-router';
import { supabase } from '@/supabase';
import { ref, onMounted } from 'vue';

const authStore = useAuthStore();
const { user } = storeToRefs(authStore);
const router = useRouter();

const stats = ref({ dropped: 0, collected: 0, totalPickups: 0 });

onMounted(async () => {
    const userId = user.value?.id;
    if (!userId) return;

    // Count seeds dropped by user
    const { count: droppedCount } = await supabase
        .from('seeds')
        .select('*', { count: 'exact', head: true })
        .eq('user_id', userId);

    // Count seeds collected by user
    const { count: collectedCount } = await supabase
        .from('collections')
        .select('*', { count: 'exact', head: true })
        .eq('user_id', userId);

    // Count total pickups on seeds the user dropped (how many times others collected your seeds)
    const { count: pickupCount } = await supabase
        .from('collections')
        .select('*, seeds!inner(*)', { count: 'exact', head: true })
        .eq('seeds.user_id', userId);

    stats.value = {
        dropped: droppedCount || 0,
        collected: collectedCount || 0,
        totalPickups: pickupCount || 0,
    };
});

const dismiss = () => modalController.dismiss();

const handleLogout = async () => {
    await authStore.signOut();
    modalController.dismiss();
    router.replace('/login');
};
</script>
