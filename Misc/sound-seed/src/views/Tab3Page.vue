<template>
  <ion-page>
    <ion-content :fullscreen="true" :style="{ '--background': 'var(--ss-bg)' }">
      <div class="min-h-full bg-ss-bg px-[10px] pt-6 pb-[120px] sm:px-3">
        <div class="mx-auto flex max-w-[720px] flex-col gap-6 sm:gap-7">

          <!-- Page title -->
          <header>
            <BaseHeader title="STATS" />
            <p class="mt-1 font-mono text-[11px] uppercase tracking-[0.16em] text-ss-text3">
              All time · {{ monthYear }}
            </p>
          </header>

          <!-- Key numbers -->
          <section class="space-y-3">
            <div class="grid grid-cols-2 gap-3 sm:grid-cols-4">
              <BaseModule
                v-for="metric in keyMetrics"
                :key="metric.label"
                padding="p-4"
                surface-class="bg-ss-surface"
                border-class="border-ss-hairline"
                class="flex flex-col gap-2"
              >
                <p class="font-mono text-[10px] uppercase tracking-[0.18em] text-ss-text3">{{ metric.label }}</p>
                <p class="text-[2rem] font-bold leading-none" :class="metric.color">{{ metric.value }}</p>
              </BaseModule>
            </div>
          </section>

          <!-- Dropped vs Collected donut -->
          <section class="space-y-3">
            <BaseHeader title="BREAKDOWN" />
            <BaseModule padding="p-0" surface-class="bg-ss-surface" border-class="border-ss-hairline" :overflow-hidden="true">
              <div class="flex items-center justify-between border-b border-ss-hairline px-4 py-2.5 font-mono text-[11px] uppercase tracking-[0.16em] text-ss-text3">
                <span>Dropped vs Collected</span>
                <span>{{ stats.dropped + stats.collected }} total</span>
              </div>
              <div class="flex items-center gap-6 p-4 sm:p-5">
                <!-- Donut -->
                <svg viewBox="0 0 100 100" width="80" height="80" class="shrink-0 -rotate-90">
                  <circle cx="50" cy="50" r="38" fill="none" stroke="rgba(255,255,255,0.06)" stroke-width="10" />
                  <circle
                    cx="50" cy="50" r="38" fill="none"
                    stroke="#5DA9FF"
                    stroke-width="10"
                    :stroke-dasharray="`${droppedArc} 239`"
                    stroke-linecap="round"
                  />
                  <circle
                    cx="50" cy="50" r="38" fill="none"
                    stroke="#2E8B57"
                    stroke-width="10"
                    :stroke-dasharray="`${collectedArc} 239`"
                    :stroke-dashoffset="-droppedArc"
                    stroke-linecap="round"
                  />
                </svg>
                <!-- Legend rows -->
                <div class="flex flex-1 flex-col gap-2.5">
                  <div class="flex items-center justify-between">
                    <div class="flex items-center gap-2">
                      <span class="h-2.5 w-2.5 shrink-0 rounded-full bg-meadow-blue"></span>
                      <span class="text-[0.82rem] text-ss-text2">Dropped</span>
                    </div>
                    <span class="font-mono text-[0.82rem] font-bold text-white">{{ stats.dropped }}</span>
                  </div>
                  <div class="flex items-center justify-between">
                    <div class="flex items-center gap-2">
                      <span class="h-2.5 w-2.5 shrink-0 rounded-full bg-meadow-lush"></span>
                      <span class="text-[0.82rem] text-ss-text2">Collected</span>
                    </div>
                    <span class="font-mono text-[0.82rem] font-bold text-white">{{ stats.collected }}</span>
                  </div>
                  <div class="border-t border-ss-hairline pt-2">
                    <p class="font-mono text-[0.7rem] text-ss-text3">
                      {{ stats.dropped + stats.collected > 0
                        ? `${Math.round(stats.collected / (stats.dropped + stats.collected) * 100)}% of activity is collecting`
                        : 'No seeds yet' }}
                    </p>
                  </div>
                </div>
              </div>
            </BaseModule>
          </section>

          <!-- 7-day bar chart -->
          <section class="space-y-3">
            <div class="flex items-baseline justify-between">
              <BaseHeader title="LAST 7 DAYS" />
              <span class="font-mono text-[10px] uppercase tracking-[0.16em] text-ss-text3">{{ weekTotal }} collections</span>
            </div>
            <BaseModule padding="p-4 sm:p-5" surface-class="bg-ss-surface" border-class="border-ss-hairline">
              <div v-if="weekTotal === 0" class="py-2 text-[0.9rem] text-ss-text2">No collections this week.</div>
              <div v-else>
                <div class="flex items-end gap-2 h-[72px]">
                  <div
                    v-for="(day, i) in weekData"
                    :key="i"
                    class="flex flex-1 flex-col items-center gap-1.5"
                  >
                    <div
                      class="w-full transition-all duration-300"
                      :style="{
                        height: day.count > 0 ? `${Math.max(8, Math.round((day.count / weekMax) * 56))}px` : '3px',
                        background: day.count > 0
                          ? (i === weekData.length - 1 ? '#00C996' : '#2E8B57')
                          : 'rgba(255,255,255,0.06)',
                      }"
                    ></div>
                  </div>
                </div>
                <div class="mt-2 flex gap-2">
                  <span
                    v-for="(day, i) in weekData"
                    :key="`lbl-${i}`"
                    class="flex-1 text-center font-mono text-[10px] uppercase tracking-[0.1em]"
                    :class="day.count > 0 ? 'text-ss-text3' : 'text-white/18'"
                  >
                    {{ day.label }}
                  </span>
                </div>
              </div>
            </BaseModule>
          </section>

          <!-- Activity line chart (6 months) -->
          <section class="space-y-3">
            <div class="flex items-baseline justify-between">
              <BaseHeader title="ACTIVITY" />
              <span class="font-mono text-[10px] uppercase tracking-[0.16em] text-ss-text3">Last 6 months</span>
            </div>
            <BaseModule padding="p-4 sm:p-5" surface-class="bg-ss-surface" border-class="border-ss-hairline">
              <div v-if="!hasMonthActivity" class="py-2 text-[0.9rem] text-ss-text2">No planting activity in the last six months.</div>
              <ActivityChart v-else :points="monthActivity" />
            </BaseModule>
          </section>

          <!-- Most popular seeds you've dropped -->
          <section class="space-y-3">
            <BaseHeader title="YOUR TOP SEEDS" />
            <BaseModule
              v-if="topDropped.length === 0"
              padding="p-4 sm:p-5"
              surface-class="bg-ss-surface"
              border-class="border-ss-hairline"
            >
              <p class="text-[0.9rem] text-ss-text2">Drop some seeds to see them ranked here.</p>
            </BaseModule>
            <BaseModule
              v-else
              padding="p-0"
              surface-class="bg-ss-surface"
              border-class="border-ss-hairline"
              :overflow-hidden="true"
            >
              <div
                v-for="(seed, i) in topDropped"
                :key="seed.id"
                class="flex items-center gap-3 px-4 py-3"
                :class="i < topDropped.length - 1 ? 'border-b border-ss-hairline' : ''"
              >
                <span class="w-5 shrink-0 font-mono text-[11px] text-ss-text3">#{{ i + 1 }}</span>
                <div class="relative h-10 w-10 shrink-0 overflow-hidden border border-ss-hairline bg-white/[0.04]">
                  <img v-if="seed.album_art_url" :src="seed.album_art_url" :alt="seed.track_name" class="h-full w-full object-cover" />
                </div>
                <div class="min-w-0 flex-1">
                  <p class="truncate text-[0.88rem] font-semibold text-white">{{ seed.track_name }}</p>
                  <p class="truncate text-[0.78rem] text-ss-text2">{{ seed.artist_name }}</p>
                  <!-- pickup progress bar -->
                  <div class="mt-1.5 h-[2px] w-full bg-white/[0.06]">
                    <div
                      class="h-full bg-meadow-lush transition-all duration-500"
                      :style="{ width: topDropped[0].pick_ups > 0 ? `${Math.round((seed.pick_ups / topDropped[0].pick_ups) * 100)}%` : '0%' }"
                    ></div>
                  </div>
                </div>
                <div class="shrink-0 text-right">
                  <span class="font-mono text-[0.88rem] font-bold text-meadow-lush">{{ seed.pick_ups }}</span>
                  <p class="font-mono text-[9px] uppercase tracking-[0.1em] text-ss-text3">pickups</p>
                </div>
              </div>
            </BaseModule>
          </section>

          <!-- Recently collected -->
          <section class="space-y-3">
            <BaseHeader title="RECENTLY COLLECTED" />
            <BaseModule
              v-if="recentCollected.length === 0"
              padding="p-4 sm:p-5"
              surface-class="bg-ss-surface"
              border-class="border-ss-hairline"
            >
              <p class="text-[0.9rem] text-ss-text2">Walk near seeds to collect them.</p>
            </BaseModule>
            <BaseModule
              v-else
              padding="p-0"
              surface-class="bg-ss-surface"
              border-class="border-ss-hairline"
              :overflow-hidden="true"
            >
              <div
                v-for="(seed, i) in recentCollected"
                :key="seed.id"
                class="flex items-center gap-3 px-4 py-3"
                :class="i < recentCollected.length - 1 ? 'border-b border-ss-hairline' : ''"
              >
                <div class="relative h-10 w-10 shrink-0 overflow-hidden border border-ss-hairline bg-white/[0.04]">
                  <img v-if="seed.album_art_url" :src="seed.album_art_url" :alt="seed.track_name" class="h-full w-full object-cover" />
                </div>
                <div class="min-w-0 flex-1">
                  <p class="truncate text-[0.88rem] font-semibold text-white">{{ seed.track_name }}</p>
                  <p class="truncate text-[0.78rem] text-ss-text2">{{ seed.artist_name }}</p>
                </div>
                <span class="shrink-0 font-mono text-[0.78rem] text-ss-text3">{{ timeAgo(seed.collected_at) }}</span>
              </div>
            </BaseModule>
          </section>

          <!-- ── Premium locked sections ────────────────────────────────────── -->
          <template v-if="!premiumStore.isPremium">

            <!-- Heatmap teaser -->
            <section class="space-y-3">
              <BaseHeader title="HEATMAP" />
              <div class="relative cursor-pointer overflow-hidden" @click="openPlusModal('See where your seeds are collected most with Meadow Plus')">
                <BaseModule padding="p-0" surface-class="bg-ss-surface" border-class="border-ss-hairline" :overflow-hidden="true">
                  <div class="h-[140px] select-none blur-sm" aria-hidden="true">
                    <div class="flex h-full flex-col justify-between p-4 opacity-40">
                      <div class="grid grid-cols-7 gap-1">
                        <div v-for="n in 28" :key="n" class="h-6 rounded-[2px]"
                          :style="`background:rgba(93,169,255,${(n * 0.037 % 0.7) + 0.1})`" />
                      </div>
                    </div>
                  </div>
                  <div class="absolute inset-0 flex flex-col items-center justify-center gap-2 bg-black/40 backdrop-blur-[2px]">
                    <ion-icon :icon="lockClosedOutline" class="text-[22px] text-meadow-lushBright" />
                    <span class="font-mono text-[10px] uppercase tracking-[0.2em] text-meadow-lushBright">Meadow Plus</span>
                    <span class="text-[12px] text-ss-text2">Map where your seeds were collected</span>
                  </div>
                </BaseModule>
              </div>
            </section>

            <!-- Collection streak teaser -->
            <section class="space-y-3">
              <BaseHeader title="COLLECTION STREAKS" />
              <div class="relative cursor-pointer overflow-hidden" @click="openPlusModal('Track your daily collection streaks with Meadow Plus')">
                <BaseModule padding="p-0" surface-class="bg-ss-surface" border-class="border-ss-hairline" :overflow-hidden="true">
                  <div class="h-[100px] select-none blur-sm" aria-hidden="true">
                    <div class="flex h-full items-center gap-6 px-5 opacity-40">
                      <div class="flex flex-col items-center gap-1">
                        <span class="text-[2.4rem] font-bold text-meadow-lushBright">7</span>
                        <span class="font-mono text-[9px] uppercase tracking-[0.14em] text-ss-text3">Day streak</span>
                      </div>
                      <div class="flex flex-col items-center gap-1">
                        <span class="text-[2.4rem] font-bold text-meadow-blue">21</span>
                        <span class="font-mono text-[9px] uppercase tracking-[0.14em] text-ss-text3">Best streak</span>
                      </div>
                    </div>
                  </div>
                  <div class="absolute inset-0 flex flex-col items-center justify-center gap-2 bg-black/40 backdrop-blur-[2px]">
                    <ion-icon :icon="lockClosedOutline" class="text-[22px] text-meadow-lushBright" />
                    <span class="font-mono text-[10px] uppercase tracking-[0.2em] text-meadow-lushBright">Meadow Plus</span>
                    <span class="text-[12px] text-ss-text2">Track how many days in a row you collect</span>
                  </div>
                </BaseModule>
              </div>
            </section>

          </template>

        </div>
      </div>
    </ion-content>
  </ion-page>
</template>

<script setup lang="ts">
import { IonPage, IonContent, IonIcon, modalController } from '@ionic/vue';
import { lockClosedOutline } from 'ionicons/icons';
import { ref, computed, onActivated } from 'vue';
import { supabase } from '@/supabase';
import ActivityChart from '@/components/ActivityChart.vue';
import BaseHeader from '@/components/base/BaseHeader.vue';
import BaseModule from '@/components/base/BaseModule.vue';
import MeadowPlusModal from '@/components/MeadowPlusModal.vue';
import { usePremiumStore } from '@/stores/premium';

const premiumStore = usePremiumStore();

const openPlusModal = async (reason: string) => {
  const modal = await modalController.create({
    component: MeadowPlusModal,
    componentProps: { triggerReason: reason },
    initialBreakpoint: 0.92,
    breakpoints: [0, 0.92, 1],
    expandToScroll: false,
  });
  await modal.present();
};

const CIRCUMFERENCE = 239;
const DAY_LABELS = ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa'];

// ── State ─────────────────────────────────────────────────────────────────────
const stats = ref({ dropped: 0, collected: 0, totalPickups: 0, uniqueArtists: 0 });
const topDropped = ref<any[]>([]);
const recentCollected = ref<any[]>([]);
const weekData = ref<{ label: string; count: number }[]>([]);
const monthActivity = ref<{ label: string; count: number }[]>([]);

// ── Derived ───────────────────────────────────────────────────────────────────
const monthYear = new Date().toLocaleDateString('en-US', { month: 'long', year: 'numeric' });

const droppedArc = computed(() => {
  const total = stats.value.dropped + stats.value.collected;
  return total === 0 ? 0 : Math.round((stats.value.dropped / total) * CIRCUMFERENCE);
});
const collectedArc = computed(() => {
  const total = stats.value.dropped + stats.value.collected;
  return total === 0 ? 0 : Math.round((stats.value.collected / total) * CIRCUMFERENCE);
});
const weekTotal = computed(() => weekData.value.reduce((sum, d) => sum + d.count, 0));
const weekMax = computed(() => Math.max(1, ...weekData.value.map(d => d.count)));
const hasMonthActivity = computed(() => monthActivity.value.some(p => p.count > 0));

const keyMetrics = computed(() => [
  { label: 'Seeds Dropped',  value: stats.value.dropped,      color: 'text-meadow-blue' },
  { label: 'Collected',      value: stats.value.collected,    color: 'text-meadow-lush' },
  { label: 'Your Pickups',   value: stats.value.totalPickups, color: 'text-meadow-teal' },
  { label: 'Unique Artists', value: stats.value.uniqueArtists, color: 'text-meadow-moss' },
]);

// ── Helpers ───────────────────────────────────────────────────────────────────
const buildWeekData = (collections: { created_at: string }[]) => {
  const days: { label: string; count: number }[] = [];
  for (let i = 6; i >= 0; i--) {
    const date = new Date(Date.now() - i * 86_400_000);
    const dateStr = date.toDateString();
    days.push({
      label: DAY_LABELS[date.getDay()],
      count: collections.filter(c => new Date(c.created_at).toDateString() === dateStr).length,
    });
  }
  return days;
};

const buildMonthActivity = (seeds: { created_at: string }[]) => {
  const now = new Date();
  const points: { label: string; count: number }[] = [];
  for (let i = 5; i >= 0; i--) {
    const start = new Date(now.getFullYear(), now.getMonth() - i, 1);
    const end   = new Date(now.getFullYear(), now.getMonth() - i + 1, 1);
    points.push({
      label: start.toLocaleDateString('en-US', { month: 'short' }),
      count: seeds.filter(s => {
        const d = new Date(s.created_at);
        return d >= start && d < end;
      }).length,
    });
  }
  return points;
};

const timeAgo = (dateStr: string) => {
  if (!dateStr) return '';
  const diff = Date.now() - new Date(dateStr).getTime();
  const mins = Math.floor(diff / 60_000);
  if (mins < 1)  return 'Just now';
  if (mins < 60) return `${mins}m`;
  const hours = Math.floor(mins / 60);
  if (hours < 24) return `${hours}h`;
  return `${Math.floor(hours / 24)}d`;
};

// ── Data loading ──────────────────────────────────────────────────────────────
const loadStats = async () => {
  const userId = (await supabase.auth.getUser()).data.user?.id;
  if (!userId) return;

  // Fire independent aggregates in parallel
  const [
    { count: droppedCount },
    { count: collectedCount },
    { count: pickupCount },
    { data: collectedSeeds },
    { data: weekActivity },
    { data: mySeeds },
    { data: recent },
  ] = await Promise.all([
    supabase.from('seeds').select('*', { count: 'exact', head: true }).eq('user_id', userId),
    supabase.from('collections').select('*', { count: 'exact', head: true }).eq('user_id', userId),
    supabase.from('collections').select('*, seeds!inner(*)', { count: 'exact', head: true }).eq('seeds.user_id', userId),
    supabase.from('collections').select('seeds(artist_name)').eq('user_id', userId),
    supabase.from('collections').select('created_at').eq('user_id', userId)
      .gte('created_at', new Date(Date.now() - 6 * 86_400_000).toISOString()),
    supabase.from('seeds').select('id, track_name, artist_name, album_art_url, created_at').eq('user_id', userId),
    supabase.from('collections')
      .select('created_at, seeds(id, track_name, artist_name, album_art_url)')
      .eq('user_id', userId).order('created_at', { ascending: false }).limit(8),
  ]);

  const artists = new Set(
    (collectedSeeds || []).map((c: any) => c.seeds?.artist_name).filter(Boolean)
  );

  stats.value = {
    dropped:       droppedCount  || 0,
    collected:     collectedCount || 0,
    totalPickups:  pickupCount   || 0,
    uniqueArtists: artists.size,
  };

  weekData.value     = buildWeekData(weekActivity || []);
  monthActivity.value = buildMonthActivity(mySeeds || []);

  // Pickup counts per seed (parallel per-seed queries)
  if (mySeeds && mySeeds.length > 0) {
    const withPickups = await Promise.all(
      (mySeeds as any[]).map(async (seed: any) => {
        const { count } = await supabase
          .from('collections').select('*', { count: 'exact', head: true }).eq('seed_id', seed.id);
        return { ...seed, pick_ups: count || 0 };
      })
    );
    topDropped.value = withPickups.sort((a, b) => b.pick_ups - a.pick_ups).slice(0, 5);
  }

  recentCollected.value = (recent || []).map((c: any) => ({
    ...c.seeds,
    collected_at: c.created_at,
  }));
};

onActivated(() => { loadStats(); });
</script>
