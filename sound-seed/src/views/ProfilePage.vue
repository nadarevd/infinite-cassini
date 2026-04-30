<template>
  <ion-page>
    <ion-content :fullscreen="true" :scroll-y="true">
      <div class="pb-28">
        <!-- Hero -->
        <div class="flex flex-col items-center pt-16 pb-6 px-5">
          <div class="relative mb-4">
            <div class="w-24 h-24 rounded-full overflow-hidden border-2 border-ss-green/60">
              <img
                v-if="avatarUrl"
                :src="avatarUrl"
                class="w-full h-full object-cover"
              />
              <div v-else class="w-full h-full flex items-center justify-center bg-ss-surface2">
                <span class="text-3xl font-extrabold text-ss-text2">{{ initials }}</span>
              </div>
            </div>
            <!-- Online dot -->
            <span class="absolute bottom-1 right-1 w-3.5 h-3.5 rounded-full bg-ss-green border-2 border-ss-bg"></span>
          </div>
          <h1 class="text-xl font-extrabold text-white tracking-tight">
            {{ displayName }}
          </h1>
          <p class="text-ss-text2 text-sm mt-0.5">{{ user?.email }}</p>
        </div>

        <div class="mx-5 mb-4 grid grid-cols-2 gap-3">
          <div class="bg-ss-surface1 border border-ss-border rounded-ss p-4">
            <p class="text-[0.68rem] uppercase tracking-widest text-ss-text3 mb-2">Account status</p>
            <p class="text-white font-semibold">{{ profile?.onboarding_completed ? 'Setup complete' : 'Setup pending' }}</p>
            <p class="text-ss-text2 text-xs mt-1">This toggle controls whether setup runs again.</p>
          </div>
          <div class="bg-ss-surface1 border border-ss-border rounded-ss p-4">
            <p class="text-[0.68rem] uppercase tracking-widest text-ss-text3 mb-2">Spotify</p>
            <p class="font-semibold" :class="hasSpotifyApiAccess ? 'text-ss-green' : hasSpotifyLinked ? 'text-yellow-300' : 'text-white'">{{ hasSpotifyApiAccess ? 'Connected' : hasSpotifyLinked ? 'Needs reconnection' : 'Not linked' }}</p>
            <p class="text-ss-text2 text-xs mt-1">Re-linking Spotify should never sign the user out of SoundSeed.</p>
          </div>
        </div>

        <!-- Stats row -->
        <div class="mx-5 bg-ss-surface1 border border-ss-border rounded-ss flex divide-x divide-ss-border mb-4">
          <div class="flex-1 flex flex-col items-center py-4">
            <span class="text-2xl font-extrabold text-ss-blue leading-none">{{ stats.dropped }}</span>
            <span class="text-[0.68rem] text-ss-text2 mt-1 uppercase tracking-wider">Dropped</span>
          </div>
          <div class="flex-1 flex flex-col items-center py-4">
            <span class="text-2xl font-extrabold text-ss-green leading-none">{{ stats.collected }}</span>
            <span class="text-[0.68rem] text-ss-text2 mt-1 uppercase tracking-wider">Collected</span>
          </div>
          <div class="flex-1 flex flex-col items-center py-4">
            <span class="text-2xl font-extrabold text-purple-400 leading-none">{{ stats.totalPickups }}</span>
            <span class="text-[0.68rem] text-ss-text2 mt-1 uppercase tracking-wider">Pickups</span>
          </div>
        </div>

        <!-- Streak card -->
        <div class="mx-5 mb-5 bg-ss-surface1 border border-ss-border rounded-ss px-4 py-3 flex items-center gap-3">
          <div class="w-10 h-10 rounded-ss bg-orange-500/10 flex items-center justify-center flex-shrink-0">
            <ion-icon :icon="flame" class="text-xl text-orange-400" />
          </div>
          <div class="flex-1 min-w-0">
            <p class="text-white font-bold text-sm">
              {{ stats.streak > 0 ? `${stats.streak} day streak` : 'No active streak' }}
            </p>
            <p class="text-ss-text3 text-xs">Collect a seed daily to keep it going</p>
          </div>
          <span
            v-if="stats.streak > 0"
            class="text-orange-400 font-extrabold text-lg"
          >🔥</span>
        </div>

        <!-- Navigate section -->
        <div class="mx-5 mb-4">
          <p class="text-ss-text3 text-[0.65rem] uppercase tracking-widest font-semibold mb-2 px-1">Navigate</p>
          <div class="bg-ss-surface1 border border-ss-border rounded-ss overflow-hidden divide-y divide-ss-border">
            <button class="menu-row" @click="router.push('/tabs/tab1')">
              <div class="menu-row-icon bg-ss-blue/10">
                <ion-icon :icon="mapOutline" class="text-ss-blue" />
              </div>
              <span class="flex-1 text-left text-white text-sm font-medium">Explore Map</span>
              <ion-icon :icon="chevronForward" class="text-ss-text3 text-base" />
            </button>
            <button class="menu-row" @click="router.push('/tabs/tab2')">
              <div class="menu-row-icon bg-ss-green/10">
                <ion-icon :icon="leafOutline" class="text-ss-green" />
              </div>
              <span class="flex-1 text-left text-white text-sm font-medium">Seed Garden</span>
              <ion-icon :icon="chevronForward" class="text-ss-text3 text-base" />
            </button>
            <button class="menu-row" @click="router.push('/tabs/tab3')">
              <div class="menu-row-icon bg-purple-500/10">
                <ion-icon :icon="statsChartOutline" class="text-purple-400" />
              </div>
              <span class="flex-1 text-left text-white text-sm font-medium">Your Stats</span>
              <ion-icon :icon="chevronForward" class="text-ss-text3 text-base" />
            </button>
          </div>
        </div>

        <!-- Settings section -->
        <div class="mx-5 mb-5">
          <p class="text-ss-text3 text-[0.65rem] uppercase tracking-widest font-semibold mb-2 px-1">Settings</p>
          <div class="bg-ss-surface1 border border-ss-border rounded-ss overflow-hidden divide-y divide-ss-border">
            <div class="menu-row">
              <div class="menu-row-icon bg-ss-green/10">
                <ion-icon :icon="flashOutline" class="text-ss-green" />
              </div>
              <div class="flex-1 min-w-0">
                <p class="text-white text-sm font-medium">Auto-Collect</p>
                <p class="text-ss-text3 text-xs">Collect seeds within 25m automatically</p>
              </div>
              <ion-toggle
                :checked="seedStore.autoCollectEnabled"
                @ionChange="seedStore.autoCollectEnabled = $event.detail.checked"
                style="--track-background-checked: var(--ss-green); --handle-background: #fff; padding: 0;"
              />
            </div>
          </div>
        </div>

        <!-- Logout -->
        <div class="mx-5">
          <button
            @click="handleLogout"
            class="w-full py-3.5 rounded-ss border border-red-500/20 text-red-400 font-semibold text-sm active:scale-[0.98] transition-transform"
          >
            Log Out
          </button>
        </div>
      </div>
    </ion-content>
  </ion-page>
</template>

<script setup lang="ts">
import { IonPage, IonContent, IonIcon, IonToggle, onIonViewDidEnter } from '@ionic/vue';
import {
  flame, mapOutline, leafOutline, statsChartOutline,
  chevronForward, flashOutline
} from 'ionicons/icons';
import { useAuthStore } from '@/stores/auth';
import { useSeedStore } from '@/stores/seeds';
import { storeToRefs } from 'pinia';
import { useRouter } from 'vue-router';
import { supabase } from '@/supabase';
import { computed, ref } from 'vue';

const authStore = useAuthStore();
const seedStore = useSeedStore();
const router = useRouter();
const { user, profile, displayName, avatarUrl, hasSpotifyLinked, hasSpotifyApiAccess } = storeToRefs(authStore);

const stats = ref({ dropped: 0, collected: 0, totalPickups: 0, streak: 0 });
const initials = computed(() => displayName.value
  .split(' ')
  .filter(Boolean)
  .slice(0, 2)
  .map((part: string) => part[0]?.toUpperCase())
  .join('') || 'SS');

const loadStats = async () => {
  const userId = user.value?.id;
  if (!userId) return;

  const [{ count: dropped }, { count: collected }, { count: pickups }] = await Promise.all([
    supabase.from('seeds').select('*', { count: 'exact', head: true }).eq('user_id', userId),
    supabase.from('collections').select('*', { count: 'exact', head: true }).eq('user_id', userId),
    supabase.from('collections').select('*, seeds!inner(*)', { count: 'exact', head: true }).eq('seeds.user_id', userId),
  ]);

  // Compute streak: count consecutive days with at least 1 collection, going back from today
  const { data: streakData } = await supabase
    .from('collections')
    .select('created_at')
    .eq('user_id', userId)
    .order('created_at', { ascending: false });

  const uniqueDays = [...new Set((streakData || []).map(c =>
    new Date(c.created_at).toDateString()
  ))];

  let streak = 0;
  if (uniqueDays.length > 0) {
    const todayStr = new Date().toDateString();
    const yesterdayStr = new Date(Date.now() - 86400000).toDateString();
    // Only count streak if active today or yesterday
    if (uniqueDays[0] === todayStr || uniqueDays[0] === yesterdayStr) {
      for (let i = 0; i < uniqueDays.length; i++) {
        const offset = uniqueDays[0] === todayStr ? i : i + 1;
        const expected = new Date(Date.now() - offset * 86400000).toDateString();
        if (uniqueDays[i] === expected) streak++;
        else break;
      }
    }
  }

  stats.value = {
    dropped: dropped || 0,
    collected: collected || 0,
    totalPickups: pickups || 0,
    streak,
  };
};

const handleLogout = async () => {
  await authStore.signOut();
  router.replace('/auth');
};

onIonViewDidEnter(() => {
  loadStats();
});
</script>

<style scoped>
.menu-row {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 12px 14px;
  width: 100%;
  background: transparent;
  transition: background 0.15s;
}

.menu-row:active {
  background: var(--ss-surface-2);
}

.menu-row-icon {
  width: 32px;
  height: 32px;
  border-radius: 6px;
  display: flex;
  align-items: center;
  justify-content: center;
  flex-shrink: 0;
  font-size: 1rem;
}
</style>
