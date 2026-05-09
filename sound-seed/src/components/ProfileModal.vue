<template>
    <div>
        <ion-header class="ion-no-border">
            <ion-toolbar>
                <ion-title>Profile</ion-title>
                <ion-buttons slot="end">
                    <ion-button @click="dismiss" class="text-ss-text2">Close</ion-button>
                </ion-buttons>
            </ion-toolbar>
        </ion-header>
        <ion-content class="ion-padding">
            <div class="flex flex-col items-center mt-4">
                    <div class="w-20 h-20 rounded-ss overflow-hidden border-2 border-ss-border mb-4">
                             <img v-if="avatarUrl" :src="avatarUrl" alt="Profile" class="w-full h-full object-cover" />
                             <div v-else class="w-full h-full flex items-center justify-center bg-ss-surface2 text-2xl font-bold text-white">{{ initials }}</div>
                    </div>
                    <h2 class="text-xl font-bold text-white">{{ displayName }}</h2>
                    <p class="text-ss-text2 text-sm">{{ user?.email }}</p>
                    <div class="flex gap-2 mt-3 text-[0.68rem] uppercase tracking-wider">
                            <span class="px-2.5 py-1 rounded-full border border-ss-border text-ss-text2">{{ profile?.onboarding_completed ? 'Setup complete' : 'Setup pending' }}</span>
                            <span class="px-2.5 py-1 rounded-full border border-ss-border" :class="hasSpotifyLinked ? 'text-ss-green' : 'text-ss-text2'">
                                    {{ hasSpotifyLinked ? 'Spotify linked' : 'Spotify optional' }}
                            </span>
                    </div>
            </div>

            <div class="grid grid-cols-3 gap-3 mt-6">
                    <div class="bg-ss-surface1 border border-ss-border rounded-ss p-3 text-center">
                            <h3 class="text-2xl font-extrabold text-ss-blue">{{ stats.dropped }}</h3>
                            <p class="text-[0.7rem] text-ss-text2 mt-1">Dropped</p>
                    </div>
                    <div class="bg-ss-surface1 border border-ss-border rounded-ss p-3 text-center">
                            <h3 class="text-2xl font-extrabold text-ss-green">{{ stats.collected }}</h3>
                            <p class="text-[0.7rem] text-ss-text2 mt-1">Collected</p>
                    </div>
                    <div class="bg-ss-surface1 border border-ss-border rounded-ss p-3 text-center">
                            <h3 class="text-2xl font-extrabold text-purple-400">{{ stats.totalPickups }}</h3>
                            <p class="text-[0.7rem] text-ss-text2 mt-1">Pickups</p>
                    </div>
            </div>

            <div class="mt-10">
                    <button @click="handleLogout" class="w-full py-3 rounded-ss border border-red-500/30 text-red-400 font-semibold text-sm active:scale-[0.98] transition-transform">
                            Log Out
                    </button>
            </div>
        </ion-content>
    </div>
</template>

<script setup lang="ts">
import { IonHeader, IonToolbar, IonTitle, IonButtons, IonButton, IonContent, modalController } from '@ionic/vue';
import { useAuthStore } from '@/stores/auth';
import { storeToRefs } from 'pinia';
import { useRouter } from 'vue-router';
import { supabase } from '@/supabase';
import { computed, ref, onMounted } from 'vue';

const authStore = useAuthStore();
const { user, profile, hasSpotifyLinked, displayName, avatarUrl } = storeToRefs(authStore);
const router = useRouter();

const stats = ref({ dropped: 0, collected: 0, totalPickups: 0 });
const initials = computed(() => displayName.value
    .split(' ')
    .filter(Boolean)
    .slice(0, 2)
    .map((part: string) => part[0]?.toUpperCase())
    .join('') || 'SS');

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
    router.replace('/auth');
};
</script>
