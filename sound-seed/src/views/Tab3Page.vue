<template>
  <ion-page>
    <ion-content :fullscreen="true" :scroll-y="true">
      <div class="px-5 pt-14 pb-28">

        <!-- Header -->
        <h1 class="text-2xl font-bold text-white mb-0.5">Your Stats</h1>
        <p class="text-ss-text2 text-sm mb-5">All time · {{ new Date().toLocaleDateString('en-US', { month: 'long', year: 'numeric' }) }}</p>

        <!-- 4 Stat Cards -->
        <div class="grid grid-cols-2 gap-3 mb-5">
          <div class="stat-card">
            <span class="stat-value text-ss-blue">{{ stats.dropped }}</span>
            <span class="stat-label">Seeds Dropped</span>
          </div>
          <div class="stat-card">
            <span class="stat-value text-ss-green">{{ stats.collected }}</span>
            <span class="stat-label">Collected</span>
          </div>
          <div class="stat-card">
            <span class="stat-value text-purple-400">{{ stats.totalPickups }}</span>
            <span class="stat-label">Your Seed Pickups</span>
          </div>
          <div class="stat-card">
            <span class="stat-value text-amber-400">{{ stats.uniqueArtists }}</span>
            <span class="stat-label">Unique Artists</span>
          </div>
        </div>

        <!-- Ratio chart + label row -->
        <div class="chart-card mb-5">
          <p class="chart-title">Dropped vs Collected</p>
          <div class="flex items-center gap-6 mt-3">
            <!-- SVG Donut -->
            <svg viewBox="0 0 100 100" width="90" height="90" class="flex-shrink-0 -rotate-90">
              <!-- Track -->
              <circle cx="50" cy="50" r="38" fill="none" stroke="#2A2A2A" stroke-width="10" />
              <!-- Dropped (blue) -->
              <circle
                cx="50" cy="50" r="38" fill="none"
                stroke="#007AFF" stroke-width="10"
                :stroke-dasharray="`${droppedArc} 239`"
                stroke-linecap="round"
              />
              <!-- Collected (green) layered on top -->
              <circle
                cx="50" cy="50" r="38" fill="none"
                stroke="#1DB954" stroke-width="10"
                :stroke-dasharray="`${collectedArc} 239`"
                :stroke-dashoffset="`${-(droppedArc)}`"
                stroke-linecap="round"
              />
            </svg>
            <!-- Legend -->
            <div class="flex flex-col gap-2 flex-1">
              <div class="flex items-center justify-between">
                <div class="flex items-center gap-2">
                  <span class="w-2.5 h-2.5 rounded-full bg-ss-blue inline-block"></span>
                  <span class="text-ss-text2 text-xs">Dropped</span>
                </div>
                <span class="text-white text-xs font-bold">{{ stats.dropped }}</span>
              </div>
              <div class="flex items-center justify-between">
                <div class="flex items-center gap-2">
                  <span class="w-2.5 h-2.5 rounded-full bg-ss-green inline-block"></span>
                  <span class="text-ss-text2 text-xs">Collected</span>
                </div>
                <span class="text-white text-xs font-bold">{{ stats.collected }}</span>
              </div>
              <div class="border-t border-ss-border pt-2 mt-1">
                <p class="text-ss-text3 text-[0.65rem]">
                  {{ stats.dropped + stats.collected > 0
                    ? `${Math.round(stats.collected / (stats.dropped + stats.collected) * 100)}% collected`
                    : 'No seeds yet' }}
                </p>
              </div>
            </div>
          </div>
        </div>

        <!-- 7-day activity chart -->
        <div class="chart-card mb-5">
          <div class="flex items-baseline justify-between mb-3">
            <p class="chart-title">Last 7 Days</p>
            <span class="text-ss-text3 text-xs">{{ weekTotal }} collections</span>
          </div>
          <div v-if="weekTotal === 0" class="text-ss-text3 text-sm py-4 text-center">No collections this week.</div>
          <div v-else class="flex items-end gap-1.5 h-16">
            <div
              v-for="(day, i) in weekData"
              :key="i"
              class="flex-1 flex flex-col items-center gap-1"
            >
              <div
                class="w-full rounded-t-sm transition-all"
                :style="{
                  height: day.count > 0 ? `${Math.max(8, Math.round((day.count / weekMax) * 52))}px` : '3px',
                  background: day.count > 0 ? (i === 6 ? 'var(--ss-green)' : 'var(--ss-blue)') : 'var(--ss-surface-2)',
                  opacity: day.count > 0 ? 1 : 0.4,
                }"
              ></div>
              <span class="text-[0.6rem] text-ss-text3">{{ day.label }}</span>
            </div>
          </div>
        </div>

        <!-- Top Seeds (with visual pickup bars) -->
        <div class="mb-5">
          <p class="chart-title mb-3">Most Popular Seeds</p>
          <div v-if="topDropped.length === 0" class="empty-card">
            <p>Drop some seeds to see them here.</p>
          </div>
          <div v-else class="flex flex-col gap-2">
            <div v-for="(seed, i) in topDropped" :key="seed.id" class="seed-row-card">
              <span class="rank">#{{ i + 1 }}</span>
              <img :src="seed.album_art_url" class="seed-art" />
              <div class="flex-1 min-w-0">
                <p class="text-white text-sm font-semibold truncate leading-tight">{{ seed.track_name }}</p>
                <p class="text-ss-text2 text-xs truncate mb-1">{{ seed.artist_name }}</p>
                <!-- Visual bar -->
                <div class="h-1 rounded-full bg-ss-surface2 overflow-hidden">
                  <div
                    class="h-full rounded-full bg-ss-green"
                    :style="{ width: topDropped[0].pick_ups > 0 ? `${Math.round((seed.pick_ups / topDropped[0].pick_ups) * 100)}%` : '0%' }"
                  ></div>
                </div>
              </div>
              <span class="text-ss-green font-extrabold text-sm flex-shrink-0">{{ seed.pick_ups || 0 }}</span>
            </div>
          </div>
        </div>

        <!-- Recent Collections -->
        <div class="mb-5">
          <p class="chart-title mb-3">Recently Collected</p>
          <div v-if="recentCollected.length === 0" class="empty-card">
            <p>Walk near seeds to collect them.</p>
          </div>
          <div v-else class="flex flex-col gap-2">
            <div v-for="seed in recentCollected" :key="seed.id" class="seed-row-card">
              <img :src="seed.album_art_url" class="seed-art" />
              <div class="flex-1 min-w-0">
                <p class="text-white text-sm font-semibold truncate">{{ seed.track_name }}</p>
                <p class="text-ss-text2 text-xs truncate">{{ seed.artist_name }}</p>
              </div>
              <span class="text-ss-text3 text-xs whitespace-nowrap">{{ timeAgo(seed.collected_at) }}</span>
            </div>
          </div>
        </div>

      </div>
    </ion-content>
  </ion-page>
</template>

<script setup lang="ts">
import { IonPage, IonContent, onIonViewDidEnter } from '@ionic/vue';
import { ref, computed } from 'vue';
import { supabase } from '@/supabase';

const CIRCUMFERENCE = 239; // 2π × 38 ≈ 238.76

const stats = ref({ dropped: 0, collected: 0, totalPickups: 0, uniqueArtists: 0 });
const topDropped = ref<any[]>([]);
const recentCollected = ref<any[]>([]);
const weekData = ref<{ label: string; count: number }[]>([]);

const droppedArc = computed(() => {
  const total = stats.value.dropped + stats.value.collected;
  if (total === 0) return 0;
  return Math.round((stats.value.dropped / total) * CIRCUMFERENCE);
});

const collectedArc = computed(() => {
  const total = stats.value.dropped + stats.value.collected;
  if (total === 0) return 0;
  return Math.round((stats.value.collected / total) * CIRCUMFERENCE);
});

const weekTotal = computed(() => weekData.value.reduce((s, d) => s + d.count, 0));
const weekMax = computed(() => Math.max(1, ...weekData.value.map(d => d.count)));

const DAY_LABELS = ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa'];

const buildWeekData = (collections: { created_at: string }[]) => {
  const days: { label: string; count: number }[] = [];
  for (let i = 6; i >= 0; i--) {
    const d = new Date(Date.now() - i * 86400000);
    const dateStr = d.toDateString();
    const count = collections.filter(c => new Date(c.created_at).toDateString() === dateStr).length;
    days.push({ label: DAY_LABELS[d.getDay()], count });
  }
  return days;
};

const loadStats = async () => {
  const userId = (await supabase.auth.getUser()).data.user?.id;
  if (!userId) return;

  const [{ count: droppedCount }, { count: collectedCount }, { count: pickupCount }] = await Promise.all([
    supabase.from('seeds').select('*', { count: 'exact', head: true }).eq('user_id', userId),
    supabase.from('collections').select('*', { count: 'exact', head: true }).eq('user_id', userId),
    supabase.from('collections').select('*, seeds!inner(*)', { count: 'exact', head: true }).eq('seeds.user_id', userId),
  ]);

  // Unique artists from collected seeds
  const { data: collectedSeeds } = await supabase
    .from('collections').select('seeds(artist_name)').eq('user_id', userId);
  const artists = new Set((collectedSeeds || []).map((c: any) => c.seeds?.artist_name).filter(Boolean));

  stats.value = {
    dropped: droppedCount || 0,
    collected: collectedCount || 0,
    totalPickups: pickupCount || 0,
    uniqueArtists: artists.size,
  };

  // 7-day activity
  const weekAgo = new Date(Date.now() - 6 * 86400000);
  weekAgo.setHours(0, 0, 0, 0);
  const { data: weekActivity } = await supabase
    .from('collections')
    .select('created_at')
    .eq('user_id', userId)
    .gte('created_at', weekAgo.toISOString());
  weekData.value = buildWeekData(weekActivity || []);

  // Top dropped seeds by pick-ups
  const { data: mySeeds } = await supabase
    .from('seeds').select('id, track_name, artist_name, album_art_url').eq('user_id', userId);

  if (mySeeds && mySeeds.length > 0) {
    const withPickups = await Promise.all(mySeeds.map(async (seed: any) => {
      const { count } = await supabase
        .from('collections').select('*', { count: 'exact', head: true }).eq('seed_id', seed.id);
      return { ...seed, pick_ups: count || 0 };
    }));
    topDropped.value = withPickups.sort((a, b) => b.pick_ups - a.pick_ups).slice(0, 5);
  }

  // Recent collections
  const { data: recent } = await supabase
    .from('collections')
    .select('created_at, seeds(id, track_name, artist_name, album_art_url)')
    .eq('user_id', userId)
    .order('created_at', { ascending: false })
    .limit(5);

  recentCollected.value = (recent || []).map((c: any) => ({
    ...c.seeds,
    collected_at: c.created_at,
  }));
};

const timeAgo = (dateStr: string) => {
  if (!dateStr) return '';
  const diff = Date.now() - new Date(dateStr).getTime();
  const mins = Math.floor(diff / 60000);
  if (mins < 1) return 'Just now';
  if (mins < 60) return `${mins}m`;
  const hours = Math.floor(mins / 60);
  if (hours < 24) return `${hours}h`;
  return `${Math.floor(hours / 24)}d`;
};

onIonViewDidEnter(() => {
  loadStats();
});
</script>

<style scoped>
.stat-card {
  background: var(--ss-surface-1);
  border: 1px solid var(--ss-border);
  border-radius: 6px;
  padding: 16px;
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.stat-value {
  font-size: 1.75rem;
  font-weight: 800;
  line-height: 1;
}

.stat-label {
  font-size: 0.72rem;
  color: var(--ss-text-2);
  font-weight: 500;
}

.chart-card {
  background: var(--ss-surface-1);
  border: 1px solid var(--ss-border);
  border-radius: 6px;
  padding: 14px 14px 12px;
}

.chart-title {
  font-size: 0.85rem;
  font-weight: 700;
  color: var(--ss-text);
}

.seed-row-card {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 10px 12px;
  background: var(--ss-surface-1);
  border: 1px solid var(--ss-border);
  border-radius: 6px;
}

.seed-art {
  width: 38px;
  height: 38px;
  border-radius: 4px;
  object-fit: cover;
  flex-shrink: 0;
}

.rank {
  font-size: 0.75rem;
  font-weight: 700;
  color: var(--ss-text-3);
  width: 20px;
  text-align: center;
  flex-shrink: 0;
}

.empty-card {
  background: var(--ss-surface-1);
  border: 1px solid var(--ss-border);
  border-radius: 6px;
  padding: 24px;
  text-align: center;
  color: var(--ss-text-3);
  font-size: 0.85rem;
}
</style>
        <!-- Header -->
        <h1 class="text-2xl font-bold text-white mb-1">Your Stats</h1>
        <p class="text-ss-text2 text-sm mb-6">Your seed activity at a glance.</p>

        <!-- Top Stats Grid -->
        <div class="grid grid-cols-2 gap-3 mb-6">
          <div class="stat-card">
            <span class="stat-value text-ss-blue">{{ stats.dropped }}</span>
            <span class="stat-label">Seeds Dropped</span>
          </div>
          <div class="stat-card">
            <span class="stat-value text-ss-green">{{ stats.collected }}</span>
            <span class="stat-label">Seeds Collected</span>
          </div>
          <div class="stat-card">
            <span class="stat-value text-purple-400">{{ stats.totalPickups }}</span>
            <span class="stat-label">Your Seed Pickups</span>
          </div>
          <div class="stat-card">
            <span class="stat-value text-amber-400">{{ stats.uniqueArtists }}</span>
            <span class="stat-label">Unique Artists</span>
          </div>
        </div>

        <!-- Top Dropped Seeds -->
        <div class="mb-6">
          <h2 class="section-title">Your Most Popular Seeds</h2>
          <p class="section-sub">Seeds you dropped, ranked by pick-ups.</p>
          <div v-if="topDropped.length === 0" class="empty-card">
            <p>Drop some seeds to see them here.</p>
          </div>
          <div v-else class="flex flex-col gap-2">
            <div v-for="(seed, i) in topDropped" :key="seed.id" class="seed-row">
              <span class="rank">#{{ i + 1 }}</span>
              <img :src="seed.album_art_url" class="seed-art" />
              <div class="flex-1 min-w-0">
                <p class="text-white text-sm font-semibold truncate">{{ seed.track_name }}</p>
                <p class="text-ss-text2 text-xs truncate">{{ seed.artist_name }}</p>
              </div>
              <span class="text-ss-green font-bold text-sm">{{ seed.pick_ups || 0 }}</span>
            </div>
          </div>
        </div>

        <!-- Recent Collections -->
        <div class="mb-6">
          <h2 class="section-title">Recently Collected</h2>
          <p class="section-sub">Last seeds you picked up.</p>
          <div v-if="recentCollected.length === 0" class="empty-card">
            <p>Walk near seeds to collect them.</p>
          </div>
          <div v-else class="flex flex-col gap-2">
            <div v-for="seed in recentCollected" :key="seed.id" class="seed-row">
              <img :src="seed.album_art_url" class="seed-art" />
              <div class="flex-1 min-w-0">
                <p class="text-white text-sm font-semibold truncate">{{ seed.track_name }}</p>
                <p class="text-ss-text2 text-xs truncate">{{ seed.artist_name }}</p>
              </div>
              <span class="text-ss-text3 text-xs whitespace-nowrap">{{ timeAgo(seed.collected_at) }}</span>
            </div>
          </div>
        </div>
      </div>
    </ion-content>
  </ion-page>
</template>

<script setup lang="ts">
import { IonPage, IonContent, onIonViewDidEnter } from '@ionic/vue';
import { ref } from 'vue';
import { supabase } from '@/supabase';

const stats = ref({ dropped: 0, collected: 0, totalPickups: 0, uniqueArtists: 0 });
const topDropped = ref<any[]>([]);
const recentCollected = ref<any[]>([]);

const loadStats = async () => {
  const userId = (await supabase.auth.getUser()).data.user?.id;
  if (!userId) return;

  // Counts
  const { count: droppedCount } = await supabase
    .from('seeds').select('*', { count: 'exact', head: true }).eq('user_id', userId);

  const { count: collectedCount } = await supabase
    .from('collections').select('*', { count: 'exact', head: true }).eq('user_id', userId);

  const { count: pickupCount } = await supabase
    .from('collections').select('*, seeds!inner(*)', { count: 'exact', head: true }).eq('seeds.user_id', userId);

  // Unique artists collected
  const { data: collectedSeeds } = await supabase
    .from('collections').select('seeds(artist_name)').eq('user_id', userId);
  const artists = new Set((collectedSeeds || []).map((c: any) => c.seeds?.artist_name).filter(Boolean));

  stats.value = {
    dropped: droppedCount || 0,
    collected: collectedCount || 0,
    totalPickups: pickupCount || 0,
    uniqueArtists: artists.size,
  };

  // Top dropped seeds by pick-ups
  const { data: mySeeds } = await supabase
    .from('seeds').select('id, track_name, artist_name, album_art_url').eq('user_id', userId);

  if (mySeeds && mySeeds.length > 0) {
    const withPickups = await Promise.all(mySeeds.map(async (seed: any) => {
      const { count } = await supabase
        .from('collections').select('*', { count: 'exact', head: true }).eq('seed_id', seed.id);
      return { ...seed, pick_ups: count || 0 };
    }));
    topDropped.value = withPickups.sort((a, b) => b.pick_ups - a.pick_ups).slice(0, 5);
  }

  // Recent collections
  const { data: recent } = await supabase
    .from('collections')
    .select('created_at, seeds(id, track_name, artist_name, album_art_url)')
    .eq('user_id', userId)
    .order('created_at', { ascending: false })
    .limit(5);

  recentCollected.value = (recent || []).map((c: any) => ({
    ...c.seeds,
    collected_at: c.created_at,
  }));
};

const timeAgo = (dateStr: string) => {
  if (!dateStr) return '';
  const diff = Date.now() - new Date(dateStr).getTime();
  const mins = Math.floor(diff / 60000);
  if (mins < 1) return 'Just now';
  if (mins < 60) return `${mins}m`;
  const hours = Math.floor(mins / 60);
  if (hours < 24) return `${hours}h`;
  return `${Math.floor(hours / 24)}d`;
};

onIonViewDidEnter(() => {
  loadStats();
});
</script>

<style scoped>
.stat-card {
  background: var(--ss-surface-1);
  border: 1px solid var(--ss-border);
  border-radius: 6px;
  padding: 16px;
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.stat-value {
  font-size: 1.75rem;
  font-weight: 800;
  line-height: 1;
}

.stat-label {
  font-size: 0.75rem;
  color: var(--ss-text-2);
  font-weight: 500;
}

.section-title {
  font-size: 1rem;
  font-weight: 700;
  color: var(--ss-text);
  margin-bottom: 2px;
}

.section-sub {
  font-size: 0.8rem;
  color: var(--ss-text-3);
  margin-bottom: 12px;
}

.seed-row {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 10px 12px;
  background: var(--ss-surface-1);
  border: 1px solid var(--ss-border);
  border-radius: 6px;
}

.seed-art {
  width: 40px;
  height: 40px;
  border-radius: 4px;
  object-fit: cover;
  flex-shrink: 0;
}

.rank {
  font-size: 0.8rem;
  font-weight: 700;
  color: var(--ss-text-3);
  width: 24px;
  text-align: center;
  flex-shrink: 0;
}

.empty-card {
  background: var(--ss-surface-1);
  border: 1px solid var(--ss-border);
  border-radius: 6px;
  padding: 24px;
  text-align: center;
  color: var(--ss-text-3);
  font-size: 0.85rem;
}
</style>
