<template>
  <ion-page>
    <ion-content :fullscreen="true">
      <!-- Floating controls -->
      <div class="pointer-events-none fixed inset-x-0 top-[calc(env(safe-area-inset-top)+12px)] z-50 flex items-center justify-between px-4">
        <button
          type="button"
          class="pointer-events-auto flex h-10 w-10 items-center justify-center rounded-full bg-black/60 text-white shadow-lg backdrop-blur-sm transition hover:bg-black/80 active:scale-[0.97]"
          @click="handleBack"
          aria-label="Go back"
        >
          <ion-icon :icon="chevronBack" class="text-[20px]" />
        </button>

        <div v-if="isSeedDetailView" class="pointer-events-auto flex items-center gap-2">
          <button
            v-for="link in quickListenLinks"
            :key="link.key"
            type="button"
            class="flex h-10 w-10 items-center justify-center border border-white/5 bg-black/60 shadow-lg backdrop-blur-sm transition hover:bg-black/80 active:scale-[0.98]"
            :aria-label="`Open ${link.label}`"
            @click="openExternal(link.href)"
          >
            <svg v-if="link.key === 'soundcloud'" viewBox="0 0 40 40" class="h-6 w-6" aria-hidden="true">
              <rect width="40" height="40" rx="0" fill="#FF7A00" />
              <path d="M11 25.6h2.1v-7.1H11v7.1Zm3.1 0h2.1v-9.1h-2.1v9.1Zm3.1 0h2.1V15h-2.1v10.6Zm3.1 0h2.1V13.8h-2.1v11.8Zm3.1 0h7.4a4.2 4.2 0 0 0 .2-8.4 6.2 6.2 0 0 0-12 1.9v6.5Z" fill="#fff" />
            </svg>
            <svg v-else viewBox="0 0 40 40" class="h-6 w-6" aria-hidden="true">
              <rect width="40" height="40" rx="0" fill="#FF2323" />
              <path d="M27.8 20.1 16.6 26.5V13.7l11.2 6.4Z" fill="#fff" />
            </svg>
          </button>
        </div>
      </div>

      <div class="min-h-full bg-ss-bg px-3 pb-12 pt-16 text-white">
        <div class="mx-auto w-full max-w-[760px]">
          <div class="mt-6">
            <BaseHeader :title="pageTitle" />
          </div>

          <div v-show="showLiveGardenMap" class="mt-4">
            <GardenMap :seeds="mapSeeds" :range="routeRange" :visible="showLiveGardenMap" />
          </div>

          <template v-if="!isSeedDetailView">
            <div class="mt-6">
              <GardenSeedSegmentToggle v-model="selectedSegment" />
            </div>

            <template v-if="isMainView">
              <div class="mt-8">
                <GardenTimeframeList :items="timeframeItems" @select="openRange" />
              </div>
            </template>

            <section v-else class="mt-6">
              <GardenSeedList
                :seeds="rangeSeeds"
                :is-loading="isRangeLoading"
                :empty-label="`No ${selectedSegment === 'collected' ? 'picked up' : 'placed'} seeds in this timeframe.`"
                :get-time-label="getSeedTimeLabel"
                @select="openSeed"
              />
            </section>
          </template>

          <template v-else-if="activeSeed">
            <div class="mt-8 space-y-8">
              <SeedInfoDetailsSection
                :track-name="activeSeed.track_name"
                :artist-name="activeSeed.artist_name"
                :album-art-url="activeSeed.album_art_url"
                :release-name="activeSeed.album_name || null"
              />

              <SeedInfoStatsSection
                :pick-ups="activeSeed.pick_ups"
                :dropped-label="formatAge(activeSeed.created_at)"
                :expiry-label="formatExpiry(activeSeed.expires_at)"
                :is-expiring-soon="isExpiringSoon(activeSeed)"
              />

              <SeedInfoAboutSection
                v-if="activeSeed.message"
                :message="activeSeed.message"
                :caption="activeSeed.author_display_name || 'Shared nearby'"
                :avatar-url="activeSeed.author_avatar_url || undefined"
              />

              <SeedInfoListenSection :links="listenLinks" />

              <section v-if="seedLocationPreview" class="space-y-4">
                <BaseHeader title="SEED LOCATION" />
                <BaseModule padding="p-0" overflow-hidden>
                  <img :src="seedLocationPreview" alt="Seed location preview" class="h-auto w-full object-cover" />
                </BaseModule>
              </section>
            </div>
          </template>
        </div>
      </div>
    </ion-content>
  </ion-page>
</template>

<script setup lang="ts">
import { IonContent, IonIcon, IonPage, toastController } from '@ionic/vue';
import {
  chevronBack,
  chevronForward,
} from 'ionicons/icons';
import { computed, onActivated, ref, watch } from 'vue';
import { useRoute, useRouter } from 'vue-router';
import BaseHeader from '@/components/base/BaseHeader.vue';
import BaseModule from '@/components/base/BaseModule.vue';
import GardenMap from '@/components/garden/GardenMap.vue';
import GardenSeedList from '@/components/garden/GardenSeedList.vue';
import GardenSeedSegmentToggle from '@/components/garden/GardenSeedSegmentToggle.vue';
import GardenTimeframeList from '@/components/garden/GardenTimeframeList.vue';
import SeedInfoAboutSection from '@/components/seed-info/SeedInfoAboutSection.vue';
import SeedInfoDetailsSection from '@/components/seed-info/SeedInfoDetailsSection.vue';
import SeedInfoListenSection from '@/components/seed-info/SeedInfoListenSection.vue';
import SeedInfoStatsSection from '@/components/seed-info/SeedInfoStatsSection.vue';
import { TAB_PATHS, buildGardenPath } from '@/router/paths';
import { useSeedStore, type Seed } from '@/stores/seeds';

type GardenRange = 'today' | 'yesterday' | 'past-7-days' | 'past-month' | 'archive';
type GardenSegment = 'collected' | 'dropped';

const HISTORY_OPTIONS: Array<{ key: GardenRange; label: string }> = [
  { key: 'today', label: 'Today' },
  { key: 'yesterday', label: 'Yesterday' },
  { key: 'past-7-days', label: 'Past 7 days' },
  { key: 'past-month', label: 'Past Month' },
  { key: 'archive', label: 'Archive' },
];

const ROUTE_LABELS: Record<GardenRange, string> = {
  today: 'Today\'s Garden',
  yesterday: 'Yesterday\'s Garden',
  'past-7-days': 'Past 7 Days',
  'past-month': 'Past Month',
  archive: 'Archive',
};

const route = useRoute();
const router = useRouter();
const seedStore = useSeedStore();

const selectedSegment = ref<GardenSegment>('dropped');
const isRangeLoading = ref(false);

const historyOptions = HISTORY_OPTIONS;

const timeframeItems = computed(() => {
  return historyOptions.map(option => ({
    key: option.key,
    label: option.label,
    summary: optionSummary(option.key),
  }));
});

const normalizeRange = (value?: string | null): GardenRange | null => {
  if (!value) return null;
  if (value === 'today' || value === 'yesterday' || value === 'past-7-days' || value === 'past-month' || value === 'archive') {
    return value;
  }
  return null;
};

const routeRange = computed<GardenRange | null>(() => normalizeRange(typeof route.params.range === 'string' ? route.params.range : null));
const routeSeedId = computed(() => (typeof route.params.seedId === 'string' ? route.params.seedId : null));
const isMainView = computed(() => !routeRange.value);
const isSeedDetailView = computed(() => Boolean(routeRange.value && routeSeedId.value));
const showLiveGardenMap = computed(() => !isSeedDetailView.value);

const pageTitle = computed(() => {
  if (!routeRange.value) return 'Garden';
  return ROUTE_LABELS[routeRange.value];
});

const startOfDay = (date = new Date()) => {
  const copy = new Date(date);
  copy.setHours(0, 0, 0, 0);
  return copy;
};

const getRangeBounds = (range: GardenRange) => {
  const now = new Date();
  const todayStart = startOfDay(now);

  if (range === 'today') {
    return { start: todayStart, end: now };
  }

  if (range === 'yesterday') {
    const yesterdayStart = new Date(todayStart);
    yesterdayStart.setDate(yesterdayStart.getDate() - 1);
    return { start: yesterdayStart, end: todayStart };
  }

  if (range === 'past-7-days') {
    const weekStart = new Date(now);
    weekStart.setDate(weekStart.getDate() - 7);
    return { start: weekStart, end: now };
  }

  if (range === 'past-month') {
    const monthStart = new Date(now);
    monthStart.setDate(monthStart.getDate() - 30);
    return { start: monthStart, end: now };
  }

  const monthStart = new Date(now);
  monthStart.setDate(monthStart.getDate() - 30);
  return { start: null, end: monthStart };
};

const seedTimestamp = (seed: Seed, segment: GardenSegment) => {
  if (segment === 'collected') return seed.collected_at || seed.created_at;
  return seed.created_at;
};

const inRange = (seed: Seed, range: GardenRange, segment: GardenSegment) => {
  const stamp = seedTimestamp(seed, segment);
  if (!stamp) return false;
  const value = new Date(stamp).getTime();
  if (Number.isNaN(value)) return false;

  const { start, end } = getRangeBounds(range);
  const afterStart = start ? value >= start.getTime() : true;
  const beforeEnd = end ? value < end.getTime() : true;

  return afterStart && beforeEnd;
};

const sortSeedsDesc = (seeds: Seed[], segment: GardenSegment) => {
  return [...seeds].sort((a, b) => {
    const aTime = new Date(seedTimestamp(a, segment) || 0).getTime();
    const bTime = new Date(seedTimestamp(b, segment) || 0).getTime();
    return bTime - aTime;
  });
};

const mainMonthSeeds = computed(() => {
  const dropped = seedStore.gardenSeeds.filter(seed => seed.is_placed && inRange(seed, 'past-month', 'dropped'));
  const picked = seedStore.gardenSeeds.filter(seed => seed.is_collected && inRange(seed, 'past-month', 'collected'));
  return [...dropped, ...picked];
});

const rangeSeeds = computed(() => {
  if (!routeRange.value) return [];

  const source = selectedSegment.value === 'collected'
    ? seedStore.gardenSeeds.filter(seed => seed.is_collected)
    : seedStore.gardenSeeds.filter(seed => seed.is_placed);

  return sortSeedsDesc(
    source.filter(seed => inRange(seed, routeRange.value!, selectedSegment.value)),
    selectedSegment.value,
  );
});

const activeSeed = computed(() => {
  if (!routeRange.value || !routeSeedId.value) return null;
  return seedStore.gardenSeeds.find(seed => seed.id === routeSeedId.value) || null;
});

const mapSeeds = computed(() => {
  if (routeRange.value) {
    return rangeSeeds.value;
  }

  return mainMonthSeeds.value;
});

const quickListenLinks = computed(() => {
  if (!activeSeed.value) return [];
  const query = encodeURIComponent(`${activeSeed.value.track_name} ${activeSeed.value.artist_name}`);

  return [
    {
      key: 'soundcloud',
      label: 'SoundCloud',
      href: `https://soundcloud.com/search?q=${query}`,
    },
    {
      key: 'youtube',
      label: 'YouTube',
      href: `https://www.youtube.com/results?search_query=${query}`,
    },
  ];
});

const listenLinks = computed(() => {
  if (!activeSeed.value) return [];

  return quickListenLinks.value.map(link => ({
    ...link,
    platform: link.key as 'soundcloud' | 'youtube',
  }));
});

const seedLocationPreview = computed(() => {
  if (!activeSeed.value?.location || !import.meta.env.VITE_MAPBOX_TOKEN) return '';

  const match = activeSeed.value.location.match(/POINT\(([-\d.]+) ([-\d.]+)\)/);
  if (!match) return '';

  const longitude = match[1];
  const latitude = match[2];
  const overlay = `pin-s+1DB954(${longitude},${latitude})`;

  return `https://api.mapbox.com/styles/v1/quadralift/cme4nh21m01md01qp9u63bp9e/static/${overlay}/${longitude},${latitude},15.2,0/900x450@2x?access_token=${import.meta.env.VITE_MAPBOX_TOKEN}`;
});

const formatAge = (dateStr?: string) => {
  if (!dateStr) return 'JUST NOW';
  const diff = Date.now() - new Date(dateStr).getTime();
  const mins = Math.max(0, Math.floor(diff / 60000));
  if (mins < 1) return 'JUST NOW';
  if (mins < 60) return `${mins} ${mins === 1 ? 'MIN' : 'MINS'} AGO`;

  const hours = Math.floor(mins / 60);
  if (hours < 24) return `${hours} ${hours === 1 ? 'HOUR' : 'HOURS'} AGO`;

  const days = Math.floor(hours / 24);
  return `${days} ${days === 1 ? 'DAY' : 'DAYS'} AGO`;
};

const formatExpiry = (dateStr?: string) => {
  if (!dateStr) return 'OPEN ENDED';

  const diff = new Date(dateStr).getTime() - Date.now();
  if (diff <= 0) return 'EXPIRED';

  const hours = Math.floor(diff / (1000 * 60 * 60));
  if (hours < 1) return '< 1 HOUR LEFT';
  if (hours < 24) return `${hours} ${hours === 1 ? 'HOUR' : 'HOURS'} LEFT`;

  const days = Math.floor(hours / 24);
  return `${days} ${days === 1 ? 'DAY' : 'DAYS'} LEFT`;
};

const isExpiringSoon = (seed: Seed) => {
  if (!seed.expires_at) return false;
  return new Date(seed.expires_at).getTime() - Date.now() < 24 * 3600000;
};

const formatClock = (dateStr?: string) => {
  if (!dateStr) return 'Detail';
  return new Date(dateStr).toLocaleTimeString([], {
    hour: 'numeric',
    minute: '2-digit',
  }).toLowerCase();
};

const optionSummary = (range: GardenRange) => {
  const isCollected = selectedSegment.value === 'collected';
  const count = seedStore.gardenSeeds.filter(seed => {
    if (isCollected && !seed.is_collected) return false;
    if (!isCollected && !seed.is_placed) return false;
    return inRange(seed, range, selectedSegment.value);
  }).length;

  const modeLabel = isCollected ? 'picked up' : 'placed';
  return `${count} ${modeLabel} seed${count === 1 ? '' : 's'}`;
};

const getSeedTimeLabel = (seed: Seed) => {
  return formatClock(seedTimestamp(seed, selectedSegment.value));
};

const fetchGardenSeeds = async () => {
  isRangeLoading.value = true;
  await seedStore.fetchGardenSeeds();
  isRangeLoading.value = false;
};

const openExternal = (href: string) => {
  window.open(href, '_blank', 'noopener,noreferrer');
};

const handleBack = () => {
  if (isSeedDetailView.value && routeRange.value) {
    router.push(buildGardenPath(routeRange.value));
    return;
  }

  if (routeRange.value) {
    router.push(TAB_PATHS.garden);
    return;
  }

  router.push(TAB_PATHS.explore);
};

const openRange = (range: GardenRange) => {
  router.push(buildGardenPath(range));
};

const openSeed = (seed: Seed) => {
  if (!routeRange.value) return;
  router.push(buildGardenPath(routeRange.value, seed.id));
};

watch([
  routeRange,
  routeSeedId,
  () => seedStore.gardenSeeds.length,
], () => {
  if (!routeRange.value && routeSeedId.value) {
    router.replace(TAB_PATHS.garden);
    return;
  }

  if (route.params.range && !routeRange.value) {
    router.replace(TAB_PATHS.garden);
    return;
  }

  if (routeRange.value && routeSeedId.value && !activeSeed.value) {
    router.replace(buildGardenPath(routeRange.value));
  }
});

onActivated(async () => {
  await fetchGardenSeeds();
});
</script>
