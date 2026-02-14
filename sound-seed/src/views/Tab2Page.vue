<template>
  <ion-page>
    <ion-content :fullscreen="true" class="garden-content">
      <!-- Premium Glassmorphism Header -->
      <div class="header-container px-6 pt-12 pb-6">
        <div class="flex items-center justify-between mb-8">
          <button class="icon-btn">
            <ion-icon :icon="arrowBack" class="text-2xl text-white"></ion-icon>
          </button>
          <div class="user-avatar-mini border-2 border-white/20 rounded-full overflow-hidden w-10 h-10">
            <img src="https://i.pravatar.cc/100?img=1" alt="Profile" />
          </div>
        </div>

        <h1 class="text-4xl font-bold text-white mb-6">Seeds</h1>

        <!-- Segmented Toggle Overlay -->
        <div class="segmented-control p-1 rounded-2xl bg-black/30 backdrop-blur-md flex">
          <button 
            @click="activeSegment = 'collected'"
            class="flex-1 py-3 rounded-xl text-sm font-semibold transition-all duration-300"
            :class="activeSegment === 'collected' ? 'bg-white/20 text-white shadow-lg' : 'text-gray-400 hover:text-white'"
          >
            Picked Up
          </button>
          <button 
            @click="activeSegment = 'placed'"
            class="flex-1 py-3 rounded-xl text-sm font-semibold transition-all duration-300"
            :class="activeSegment === 'placed' ? 'bg-white/20 text-white shadow-lg' : 'text-gray-400 hover:text-white'"
          >
            Placed by You
          </button>
        </div>
      </div>

      <!-- Seeds List grouped by Time -->
      <div class="px-6 pb-20">
        <div v-for="(group, dateLabel) in groupedSeeds" :key="dateLabel" class="mb-8">
          <div class="flex items-center justify-between mb-4">
            <h2 class="text-xl font-bold text-white/90">{{ dateLabel }}</h2>
            <span class="text-sm text-gray-400">{{ group.length }} Seeds</span>
          </div>

          <div class="space-y-4">
            <div 
              v-for="seed in group" 
              :key="seed.id" 
              class="seed-card flex items-center p-3 rounded-2xl bg-white/5 backdrop-blur-xl border border-white/10 active:scale-[0.98] transition-all"
            >
              <div class="w-14 h-14 rounded-xl overflow-hidden shadow-lg mr-4 flex-shrink-0">
                <img :src="seed.album_art_url" :alt="seed.track_name" class="w-full h-full object-cover" />
              </div>
              <div class="flex-1 min-w-0">
                <h3 class="text-white font-semibold truncate">{{ seed.track_name }}</h3>
                <p class="text-gray-400 text-sm truncate">{{ seed.artist_name }}</p>
              </div>
              <div class="flex flex-col items-end ml-2">
                <span class="text-gray-400 text-xs mb-1">{{ formatTime(seed.created_at) }}</span>
                <ion-icon :icon="chevronForward" class="text-white/30"></ion-icon>
              </div>
            </div>
          </div>
        </div>

        <!-- Empty State -->
        <div v-if="Object.keys(groupedSeeds).length === 0 && !isLoading" class="text-center py-20">
          <ion-icon :icon="leafOutline" class="text-6xl text-white/10 mb-4"></ion-icon>
          <p class="text-gray-400">No seeds found in your garden yet.</p>
        </div>
      </div>

    </ion-content>
  </ion-page>
</template>

<script setup lang="ts">
import { IonPage, IonContent, IonIcon } from '@ionic/vue';
import { arrowBack, chevronForward, leafOutline } from 'ionicons/icons';
import { ref, computed, onMounted } from 'vue';
import { useSeedStore } from '@/stores/seeds';

const seedStore = useSeedStore();
const activeSegment = ref<'collected' | 'placed'>('collected');
const isLoading = ref(false);

onMounted(async () => {
    isLoading.value = true;
    await seedStore.fetchGardenSeeds();
    isLoading.value = false;
});

// Group seeds by date for the list
const groupedSeeds = computed(() => {
    const list = activeSegment.value === 'collected' 
        ? seedStore.gardenSeeds.filter(s => s.is_collected)
        : seedStore.gardenSeeds.filter(s => s.is_placed);

    const groups: Record<string, any[]> = {};

    list.sort((a, b) => new Date(b.created_at).getTime() - new Date(a.created_at).getTime());

    const now = new Date();
    const todayStr = now.toDateString();
    
    const yesterday = new Date(now);
    yesterday.setDate(now.getDate() - 1);
    const yesterdayStr = yesterday.toDateString();

    list.forEach(seed => {
        const seedDate = new Date(seed.created_at);
        const seedDateStr = seedDate.toDateString();
        let label = '';

        if (seedDateStr === todayStr) {
            label = 'Today';
        } else if (seedDateStr === yesterdayStr) {
            label = 'Yesterday';
        } else {
            const diffDays = Math.floor((now.getTime() - seedDate.getTime()) / (1000 * 60 * 60 * 24));
            if (diffDays < 7) {
                label = 'Past Week';
            } else {
                label = seedDate.toLocaleDateString(undefined, { month: 'long', day: 'numeric' });
            }
        }

        if (!groups[label]) groups[label] = [];
        groups[label].push(seed);
    });

    return groups;
});

const formatTime = (dateStr: string) => {
    return new Date(dateStr).toLocaleTimeString(undefined, {
        hour: 'numeric',
        minute: '2-digit',
        hour12: true
    });
};
</script>

<style scoped>
.garden-content {
  --background: #0f172a; /* Slate 900 */
  background: linear-gradient(to bottom, #1e293b, #0f172a);
}

.header-container {
  background: linear-gradient(to bottom, rgba(0,0,0,0.4), transparent);
}

.icon-btn {
  @apply w-10 h-10 flex items-center justify-center rounded-full bg-white/10 backdrop-blur-md active:scale-90 transition-all;
}

.segmented-control {
  box-shadow: 0 4px 30px rgba(0, 0, 0, 0.1);
}

/* Glassmorphism card effect */
.seed-card {
  box-shadow: 0 8px 32px 0 rgba(0, 0, 0, 0.3);
}

/* Hide scrollbar for cleaner look */
ion-content::part(scroll) {
  scrollbar-width: none;
  -ms-overflow-style: none;
}
ion-content::part(scroll)::-webkit-scrollbar {
  display: none;
}
</style>
