<template>
  <ion-page>
    <ion-content :fullscreen="true">
      <div class="min-h-full bg-ss-bg px-3 pb-12 pt-6 text-white">
        <div class="mx-auto w-full max-w-[760px]">
          <div class="flex items-center justify-between">
            <button
              type="button"
              class="flex h-12 w-12 items-center justify-center rounded-full bg-white/[0.06] text-white transition hover:bg-white/[0.1] active:scale-[0.97]"
              @click="handleBack"
              aria-label="Go back"
            >
              <ion-icon :icon="chevronBack" class="text-[30px]" />
            </button>

            <div v-if="isSeedDetailView" class="flex items-center gap-2">
              <button
                v-for="link in quickListenLinks"
                :key="link.key"
                type="button"
                class="flex h-14 w-14 items-center justify-center border border-white/5 bg-white/[0.04] transition hover:bg-white/[0.09] active:scale-[0.98]"
                :aria-label="`Open ${link.label}`"
                @click="openExternal(link.href)"
              >
                <svg v-if="link.key === 'spotify'" viewBox="0 0 40 40" class="h-9 w-9" aria-hidden="true">
                  <circle cx="20" cy="20" r="20" fill="#1ED760" />
                  <path d="M11.4 15.7c5.6-1.7 12-1.2 17.8 1.4" stroke="#fff" stroke-linecap="round" stroke-width="2.8" />
                  <path d="M12.9 20.5c4.8-1.3 9.9-.9 14.5 1.1" stroke="#fff" stroke-linecap="round" stroke-width="2.4" />
                  <path d="M14.7 25.1c3.5-.9 7.3-.6 10.6.8" stroke="#fff" stroke-linecap="round" stroke-width="2.1" />
                </svg>
                <svg v-else-if="link.key === 'soundcloud'" viewBox="0 0 40 40" class="h-9 w-9" aria-hidden="true">
                  <rect width="40" height="40" rx="0" fill="#FF7A00" />
                  <path d="M11 25.6h2.1v-7.1H11v7.1Zm3.1 0h2.1v-9.1h-2.1v9.1Zm3.1 0h2.1V15h-2.1v10.6Zm3.1 0h2.1V13.8h-2.1v11.8Zm3.1 0h7.4a4.2 4.2 0 0 0 .2-8.4 6.2 6.2 0 0 0-12 1.9v6.5Z" fill="#fff" />
                </svg>
                <svg v-else viewBox="0 0 40 40" class="h-9 w-9" aria-hidden="true">
                  <rect width="40" height="40" rx="0" fill="#FF2323" />
                  <path d="M27.8 20.1 16.6 26.5V13.7l11.2 6.4Z" fill="#fff" />
                </svg>
              </button>
            </div>
          </div>

          <div class="mt-6">
            <BaseHeader :title="pageTitle" />
          </div>

          <BaseModule v-if="showLiveGardenMap" class="mt-4" padding="p-0" overflow-hidden>
            <div ref="gardenMapElement" class="h-[280px] w-full sm:h-[360px]"></div>
          </BaseModule>

          <template v-if="!isSeedDetailView">
            <div class="mt-6">
              <GardenSeedSegmentToggle v-model="selectedSegment" />
            </div>

            <template v-if="isMainView">
              <div class="mt-8">
                <GardenTimeframeList :items="timeframeItems" @select="openRange" />
              </div>

              <section class="mt-8 space-y-4">
                <BaseHeader title="ACTIONS" />
                <BaseModule padding="p-0" overflow-hidden>
                  <button
                    type="button"
                    class="flex w-full items-center gap-4 border border-ss-green p-4 text-left transition hover:bg-white/[0.03]"
                    :disabled="playlistBusy"
                    @click="handleBufferPlaylist"
                  >
                    <span class="flex h-16 w-16 items-center justify-center rounded-[14px] bg-[#1ED760]/20">
                      <svg viewBox="0 0 40 40" class="h-12 w-12" aria-hidden="true">
                        <circle cx="20" cy="20" r="20" fill="#1ED760" />
                        <path d="M11.4 15.7c5.6-1.7 12-1.2 17.8 1.4" stroke="#fff" stroke-linecap="round" stroke-width="2.8" />
                        <path d="M12.9 20.5c4.8-1.3 9.9-.9 14.5 1.1" stroke="#fff" stroke-linecap="round" stroke-width="2.4" />
                        <path d="M14.7 25.1c3.5-.9 7.3-.6 10.6.8" stroke="#fff" stroke-linecap="round" stroke-width="2.1" />
                      </svg>
                    </span>
                    <span class="min-w-0 flex-1">
                      <span class="block text-[16px] font-medium text-white">
                        {{ playlistBusy ? 'Updating Buffer Playlist…' : 'Update Buffer Playlist' }}
                      </span>
                      <span class="mt-1 block text-[14px] text-ss-text3">
                        {{ seedStore.autoCollectEnabled ? 'Auto gather is on' : 'Auto gather is off' }}
                      </span>
                    </span>
                    <ion-icon :icon="hammerOutline" class="text-[24px] text-ss-text2" />
                  </button>
                </BaseModule>
              </section>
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
import { IonContent, IonIcon, IonPage, onIonViewDidEnter, toastController } from '@ionic/vue';
import {
  chevronBack,
  chevronForward,
  hammerOutline,
} from 'ionicons/icons';
import mapboxgl from 'mapbox-gl';
import 'mapbox-gl/dist/mapbox-gl.css';
import { computed, getCurrentInstance, nextTick, onUnmounted, ref, shallowRef, watch } from 'vue';
import { useRoute, useRouter } from 'vue-router';
import BaseHeader from '@/components/base/BaseHeader.vue';
import BaseModule from '@/components/base/BaseModule.vue';
import GardenSeedList from '@/components/garden/GardenSeedList.vue';
import GardenSeedSegmentToggle from '@/components/garden/GardenSeedSegmentToggle.vue';
import GardenTimeframeList from '@/components/garden/GardenTimeframeList.vue';
import SeedInfoAboutSection from '@/components/seed-info/SeedInfoAboutSection.vue';
import SeedInfoDetailsSection from '@/components/seed-info/SeedInfoDetailsSection.vue';
import SeedInfoListenSection from '@/components/seed-info/SeedInfoListenSection.vue';
import SeedInfoStatsSection from '@/components/seed-info/SeedInfoStatsSection.vue';
import {
  addTracksToPlaylist,
  createPlaylist,
  getCurrentSpotifyUser,
  listCurrentUserPlaylists,
} from '@/services/spotify';
import { mountSeedMarkerElement, unmountSeedMarkerElement, useMapStore } from '@/stores/map';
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
const mapStore = useMapStore();
const vueInstance = getCurrentInstance();

const selectedSegment = ref<GardenSegment>('dropped');
const isRangeLoading = ref(false);
const playlistBusy = ref(false);
const gardenMapElement = ref<HTMLElement | null>(null);

const gardenMap = shallowRef<mapboxgl.Map | null>(null);
const gardenMarkers = shallowRef<mapboxgl.Marker[]>([]);
const mapReady = ref(false);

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

const parseSeedCoords = (location: string | any): [number, number] | null => {
  if (typeof location === 'object' && Array.isArray(location.coordinates)) {
    const [lng, lat] = location.coordinates as [number, number];
    if (!Number.isFinite(lng) || !Number.isFinite(lat)) return null;
    return [lng, lat];
  }

  if (typeof location !== 'string') return null;
  const match = location.match(/POINT\(([-\d.]+) ([-\d.]+)\)/);
  if (!match) return null;

  const lng = parseFloat(match[1]);
  const lat = parseFloat(match[2]);
  if (!Number.isFinite(lng) || !Number.isFinite(lat)) return null;

  return [lng, lat];
};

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
  if (isSeedDetailView.value && activeSeed.value) {
    return [activeSeed.value];
  }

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
      key: 'spotify',
      label: 'Spotify',
      href: activeSeed.value.spotify_track_id
        ? `https://open.spotify.com/track/${activeSeed.value.spotify_track_id}`
        : `https://open.spotify.com/search/${query}`,
    },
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
    platform: link.key as 'spotify' | 'soundcloud' | 'youtube',
    subtitle: link.key === 'spotify'
      ? (seedStore.autoCollectEnabled ? 'Auto gather is on' : 'Auto gather is off')
      : undefined,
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

const rangeZoom = (range: GardenRange | null, single = false) => {
  if (single) return 16.3;
  if (range === 'today') return 15.4;
  if (range === 'yesterday') return 14.8;
  if (range === 'past-7-days') return 13.8;
  if (range === 'past-month') return 12.9;
  if (range === 'archive') return 11.8;
  return 12.7;
};

const initGardenMap = () => {
  if (gardenMap.value || !gardenMapElement.value) return;

  const loc = mapStore.userLocation;
  const center: [number, number] = loc
    ? [loc.longitude, loc.latitude]
    : [-79.3832, 43.6532];

  mapboxgl.accessToken = import.meta.env.VITE_MAPBOX_TOKEN;
  gardenMap.value = new mapboxgl.Map({
    container: gardenMapElement.value,
    style: 'mapbox://styles/quadralift/cme4nh21m01md01qp9u63bp9e',
    center,
    zoom: 12.7,
    interactive: false,
    attributionControl: false,
    dragRotate: false,
  });

  gardenMap.value.on('load', () => {
    mapReady.value = true;
    gardenMap.value?.resize();
    renderMapSeeds();
  });
};

const clearMapMarkers = () => {
  gardenMarkers.value.forEach(marker => {
    unmountSeedMarkerElement(marker.getElement());
    marker.remove();
  });
  gardenMarkers.value = [];
};

const renderMapSeeds = () => {
  if (!showLiveGardenMap.value || !gardenMap.value || !mapReady.value) return;

  clearMapMarkers();

  const seeds = mapSeeds.value;

  for (const seed of seeds) {
    const coords = parseSeedCoords(seed.location);
    if (!coords) continue;

    const markerElement = mountSeedMarkerElement(
      seed.id,
      seed,
      vueInstance?.appContext,
      undefined,
      { interactive: false },
    );

    const marker = new mapboxgl.Marker({ element: markerElement })
      .setLngLat(coords)
      .addTo(gardenMap.value);

    gardenMarkers.value.push(marker);
  }

  if (!seeds.length) {
    const loc = mapStore.userLocation;
    gardenMap.value.flyTo({
      center: loc ? [loc.longitude, loc.latitude] : [-79.3832, 43.6532],
      zoom: rangeZoom(routeRange.value),
      essential: true,
    });
    return;
  }

  const validCoords = seeds
    .map(seed => parseSeedCoords(seed.location))
    .filter((coords): coords is [number, number] => {
      if (!coords) return false;
      return Number.isFinite(coords[0]) && Number.isFinite(coords[1]);
    });

  if (!validCoords.length) {
    const loc = mapStore.userLocation;
    gardenMap.value.flyTo({
      center: loc ? [loc.longitude, loc.latitude] : [-79.3832, 43.6532],
      zoom: rangeZoom(routeRange.value),
      essential: true,
    });
    return;
  }

  if (validCoords.length === 1) {
    gardenMap.value.flyTo({
      center: validCoords[0],
      zoom: rangeZoom(routeRange.value, true),
      essential: true,
    });
    return;
  }

  try {
    const bounds = new mapboxgl.LngLatBounds();
    validCoords.forEach(coord => bounds.extend(coord));
    gardenMap.value.fitBounds(bounds, {
      padding: 40,
      maxZoom: rangeZoom(routeRange.value),
      duration: 500,
      essential: true,
    });
  } catch (error) {
    console.warn('Garden map bounds failed, falling back to first seed center.', error);
    gardenMap.value.flyTo({
      center: validCoords[0],
      zoom: rangeZoom(routeRange.value, true),
      essential: true,
    });
  }
};

const destroyGardenMap = () => {
  clearMapMarkers();
  gardenMap.value?.remove();
  gardenMap.value = null;
  mapReady.value = false;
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
    router.push(`/tabs/tab2/main/${routeRange.value}`);
    return;
  }

  if (routeRange.value) {
    router.push('/tabs/tab2/main');
    return;
  }

  router.push('/tabs/tab1');
};

const openRange = (range: GardenRange) => {
  router.push(`/tabs/tab2/main/${range}`);
};

const openSeed = (seed: Seed) => {
  if (!routeRange.value) return;
  router.push(`/tabs/tab2/main/${routeRange.value}/${seed.id}`);
};

const toastMessage = async (message: string, color: 'success' | 'warning' | 'danger' = 'success') => {
  const toast = await toastController.create({
    message,
    duration: 2200,
    color,
    position: 'top',
  });
  await toast.present();
};

const handleBufferPlaylist = async () => {
  if (playlistBusy.value) return;

  const collectedMonthSeeds = seedStore.gardenSeeds.filter(seed => seed.is_collected && inRange(seed, 'past-month', 'collected'));
  const trackIds = [...new Set(collectedMonthSeeds.map(seed => seed.spotify_track_id).filter(Boolean))];

  if (!trackIds.length) {
    await toastMessage('No picked-up tracks in the last month to add.', 'warning');
    return;
  }

  playlistBusy.value = true;

  try {
    const playlistName = 'SoundSeed Buffer';
    const playlists = await listCurrentUserPlaylists();
    let playlist = playlists.find((item: any) => item?.name?.toLowerCase?.() === playlistName.toLowerCase());

    if (!playlist) {
      const currentUser = await getCurrentSpotifyUser();
      playlist = await createPlaylist(currentUser.id, {
        name: playlistName,
        description: 'Buffer playlist generated from picked-up SoundSeed tracks.',
        isPublic: false,
      });
    }

    await addTracksToPlaylist(
      playlist.id,
      trackIds.map(id => `spotify:track:${id}`),
    );

    await toastMessage(`Buffer playlist updated with ${trackIds.length} track${trackIds.length === 1 ? '' : 's'}.`);
  } catch (error: any) {
    if (error?.message === 'SPOTIFY_SCOPE_MISSING') {
      await toastMessage('Spotify permissions changed. Reconnect Spotify in setup to manage playlists.', 'warning');
    } else if (error?.message === 'SPOTIFY_AUTH_EXPIRED' || error?.message === 'SPOTIFY_LINK_REQUIRED') {
      await toastMessage('Spotify needs reconnection before updating your buffer playlist.', 'warning');
    } else {
      await toastMessage('Unable to update buffer playlist right now.', 'danger');
    }
   } finally {
     playlistBusy.value = false;
   }
 };

watch([
  routeRange,
  routeSeedId,
  selectedSegment,
  () => seedStore.gardenSeeds.length,
], async () => {
  if (!routeRange.value && routeSeedId.value) {
    router.replace('/tabs/tab2/main');
    return;
  }

  if (route.params.range && !routeRange.value) {
    router.replace('/tabs/tab2/main');
    return;
  }

  if (routeRange.value && routeSeedId.value && !activeSeed.value) {
    router.replace(`/tabs/tab2/main/${routeRange.value}`);
    return;
  }

  await nextTick();
  if (showLiveGardenMap.value && !gardenMap.value) {
    initGardenMap();
  }
  gardenMap.value?.resize();
  renderMapSeeds();
}, { flush: 'post' });

onIonViewDidEnter(async () => {
  await nextTick();
  if (showLiveGardenMap.value) {
    initGardenMap();
  }
  await fetchGardenSeeds();
  await nextTick();
  gardenMap.value?.resize();
  renderMapSeeds();
});

onUnmounted(() => {
  destroyGardenMap();
});
</script>
