<template>
  <ion-content class="seed-info-content" :fullscreen="true">
    <div class="min-h-full bg-meadow-bg pb-6 pt-3">
      <SeedInfoActionDock
        :collecting="collecting"
        :collected="collected"
        :can-collect="canCollect"
        :is-own-seed="isOwnSeedAuthor"
        :is-liked="seedView.is_liked_by_user"
        :liking="liking"
        @collect="handleCollect"
        @like="handleLike"
        @dismiss="dismiss"
      />

      <div v-if="isLocked" class="px-2.5 pb-3">
        <BaseModule padding="p-0" surface-class="bg-meadow-canvas" border-class="border-meadow-lineStrong" corner-accent>
          <div class="flex items-center justify-between border-b border-meadow-line px-3 py-2 font-mono text-[10px] uppercase tracking-[0.16em] text-meadow-text3">
            <span>Hidden Nearby Seed</span>
            <span>Lock Active</span>
          </div>
          <div class="px-3 py-3">
            <p class="font-mono text-[0.88rem] uppercase tracking-[0.1em] text-meadow-text">{{ distanceLabel || 'Seed nearby' }}</p>
            <p class="mt-2 text-[0.82rem] leading-5 text-meadow-text2">{{ unlockLabel }}</p>
          </div>
        </BaseModule>
      </div>

      <div class="px-2.5 pb-6">
        <div class="space-y-5 pb-10">
          <SeedInfoDetailsSection
            :track-name="displayTrackName"
            :artist-name="displayArtistName"
            :album-art-url="displayAlbumArtUrl"
            :release-name="displayReleaseName"
            :preview-url="displayPreviewUrl"
            :preview-loading="false"
            :can-request-preview="false"
            :artist-clickable="!isLocked"
            @artist-click="handleArtistClick"
          />

          <SeedInfoStatsSection
            :pick-ups="isLocked ? undefined : seedView.pick_ups"
            :likes-count="isLocked ? undefined : seedView.likes_count"
            :distance-label="isLocked ? distanceLabel : undefined"
            :dropped-label="droppedLabel"
            :expiry-label="expiryLabel"
            :is-expiring-soon="isExpiringSoon"
          />

          <SeedInfoAboutSection
            v-if="!isLocked && seedView.message"
            :message="seedView.message"
            :caption="authorName"
            :avatar-url="authorAvatarUrl"
            :author-clickable="Boolean(seedView.user_id)"
            @author-click="handleAuthorClick"
          />

          <SeedInfoPlaybackSection
            v-if="hasEmbeddedPlayback"
            :track-name="seedView.track_name"
            :artist-name="seedView.artist_name"
            :album-art-url="seedView.album_art_url"
            :provider-id="seedView.provider_id"
            :provider-track-id="seedView.provider_track_id"
            :external-url="playbackExternalUrl"
          />

          <div v-if="!isLocked">
            <SeedInfoListenSection :links="listenLinks" />
          </div>

          <SeedInfoPickupLocationSection
            v-if="!isLocked && pickupPreviewUrl"
            :image-url="pickupPreviewUrl"
          />
        </div>
      </div>
    </div>
  </ion-content>
</template>

<script setup lang="ts">
import { IonContent, modalController, toastController } from '@ionic/vue';
import { storeToRefs } from 'pinia';
import { computed, ref, watch, onMounted } from 'vue';
import { useRouter } from 'vue-router';
import SeedInfoAboutSection from '@/components/seed-info/SeedInfoAboutSection.vue';
import SeedInfoActionDock from '@/components/seed-info/SeedInfoActionDock.vue';
import SeedInfoDetailsSection from '@/components/seed-info/SeedInfoDetailsSection.vue';
import SeedInfoListenSection from '@/components/seed-info/SeedInfoListenSection.vue';
import SeedInfoPlaybackSection from '@/components/seed-info/SeedInfoPlaybackSection.vue';
import SeedInfoPickupLocationSection from '@/components/seed-info/SeedInfoPickupLocationSection.vue';
import SeedInfoStatsSection from '@/components/seed-info/SeedInfoStatsSection.vue';
import BaseModule from '@/components/base/BaseModule.vue';
import PublicProfileSheet from '@/components/PublicProfileSheet.vue';
import { supabase } from '@/supabase';
import { useAuthStore } from '@/stores/auth';
import type { MusicProviderId } from '@/types/music';
import { SEED_PICKUP_RADIUS_METERS, useSeedStore } from '@/stores/seeds';

interface SeedInfoSeed {
  id: string;
  user_id?: string;
  provider_id?: MusicProviderId | null;
  provider_track_id?: string | null;
  track_name: string;
  artist_name: string;
  album_art_url?: string;
  album_name?: string | null;
  preview_url?: string | null;
  author_display_name?: string | null;
  author_avatar_url?: string | null;
  message?: string;
  created_at: string;
  expires_at?: string;
  pick_ups?: number;
  likes_count?: number;
  is_liked_by_user?: boolean;
  location?: string;
  distance_meters?: number | string | null;
  is_collectible?: boolean | string | null;
  is_hidden?: boolean | string | null;
}

const props = defineProps<{
  seed: SeedInfoSeed;
}>();

const seedStore = useSeedStore();
const authStore = useAuthStore();
const router = useRouter();
const { nearbySeeds } = storeToRefs(seedStore);
const { user } = storeToRefs(authStore);
const collecting = ref(false);
const collected = ref(false);
const albumName = ref<string | null>(props.seed.album_name ?? null);
const previewUrl = ref<string | null>(props.seed.preview_url ?? null);
const navigatingToAuthor = ref(false);
const liking = ref(false);

const liveSeed = computed(() => nearbySeeds.value.find(seed => seed.id === props.seed.id));
const seedView = computed<SeedInfoSeed>(() => {
  const merged = {
    ...props.seed,
    ...(liveSeed.value || {}),
  };
  return merged as SeedInfoSeed;
});

const distanceMeters = computed(() => {
  const raw = seedView.value.distance_meters;
  if (raw === null || raw === undefined || raw === '') return null;

  const value = Number(raw);
  return Number.isFinite(value) ? Math.max(0, Math.round(value)) : null;
});

const isOwnSeedAuthor = computed(() => !!user.value?.id && !!seedView.value.user_id && seedView.value.user_id === user.value.id);

const isWithinPickupRange = computed(() => {
  const value = seedView.value.is_collectible;
  if (value === true || value === 'true') return true;
  if (value === false || value === 'false') return false;
  if (distanceMeters.value === null) return true;
  return distanceMeters.value <= SEED_PICKUP_RADIUS_METERS;
});

const canCollect = computed(() => {
  return !isOwnSeedAuthor.value && isWithinPickupRange.value;
});

const isLocked = computed(() => !isWithinPickupRange.value);
const distanceLabel = computed(() => distanceMeters.value === null ? '' : `${distanceMeters.value} m away`);
const isLikelyYouTubeVideoId = (value?: string | null) => typeof value === 'string' && /^[A-Za-z0-9_-]{11}$/.test(value);
const unlockLabel = computed(() => {
  if (distanceMeters.value === null) {
    return `Move within ${SEED_PICKUP_RADIUS_METERS} m to reveal and collect this seed.`;
  }

  const remainingDistance = Math.max(0, distanceMeters.value - SEED_PICKUP_RADIUS_METERS);
  if (remainingDistance <= 0) {
    return `Move within ${SEED_PICKUP_RADIUS_METERS} m to reveal and collect this seed.`;
  }

  return `Move ${remainingDistance} m closer to reveal and collect this seed.`;
});

const displayTrackName = computed(() => isLocked.value ? 'Hidden Seed' : seedView.value.track_name);
const displayArtistName = computed(() => isLocked.value ? (distanceLabel.value || 'Move closer to unlock') : seedView.value.artist_name);
const displayAlbumArtUrl = computed(() => isLocked.value ? undefined : seedView.value.album_art_url);
const displayReleaseName = computed(() => isLocked.value ? unlockLabel.value : albumName.value);
const displayPreviewUrl = computed(() => isLocked.value ? null : previewUrl.value);
const authorName = computed(() => isLocked.value ? 'Hidden nearby' : seedView.value.author_display_name || 'Shared nearby');
const authorAvatarUrl = computed(() => isLocked.value ? undefined : seedView.value.author_avatar_url || undefined);
const hasEmbeddedPlayback = computed(() => {
  return !isLocked.value
    && seedView.value.provider_id === 'youtube'
    && isLikelyYouTubeVideoId(seedView.value.provider_track_id);
});
const playbackExternalUrl = computed(() => {
  if (!hasEmbeddedPlayback.value || !seedView.value.provider_track_id) return '';

  return `https://music.youtube.com/watch?v=${encodeURIComponent(seedView.value.provider_track_id)}`;
});

const isExpiringSoon = computed(() => {
  if (!seedView.value.expires_at) return false;
  const hoursLeft = (new Date(seedView.value.expires_at).getTime() - Date.now()) / (1000 * 60 * 60);
  return hoursLeft < 24;
});

const droppedLabel = computed(() => formatAge(seedView.value.created_at));
const expiryLabel = computed(() => formatExpiry(seedView.value.expires_at));
const pickupPreviewUrl = computed(() => {
  if (isLocked.value || !seedView.value.location || !import.meta.env.VITE_MAPBOX_TOKEN) return '';

  const match = seedView.value.location.match(/POINT\(([-\d.]+) ([-\d.]+)\)/);
  if (!match) return '';

  const longitude = Number(match[1]);
  const latitude = Number(match[2]);
  if (!Number.isFinite(longitude) || !Number.isFinite(latitude)) return '';

  const overlay = `pin-s+1DB954(${longitude},${latitude})`;

  return `https://api.mapbox.com/styles/v1/mapbox/dark-v11/static/${overlay}/${longitude},${latitude},17.0,0/720x480@2x?access_token=${import.meta.env.VITE_MAPBOX_TOKEN}`;
});

const listenLinks = computed(() => {
  const searchQuery = encodeURIComponent(`${seedView.value.track_name} ${seedView.value.artist_name}`);
  const youtubeTrackUrl = hasEmbeddedPlayback.value && seedView.value.provider_track_id
    ? `https://music.youtube.com/watch?v=${encodeURIComponent(seedView.value.provider_track_id)}`
    : `https://www.youtube.com/results?search_query=${searchQuery}`;

  return [
    {
      key: 'youtube',
      label: 'YouTube',
      href: youtubeTrackUrl,
      platform: 'youtube' as const,
    },
    {
      key: 'soundcloud',
      label: 'SoundCloud',
      href: `https://soundcloud.com/search?q=${searchQuery}`,
      platform: 'soundcloud' as const,
    },
  ];
});

watch(
  () => [seedView.value.album_name, seedView.value.preview_url] as const,
  ([nextAlbumName, nextPreviewUrl]) => {
    if (nextAlbumName) {
      albumName.value = nextAlbumName;
    }

    if (nextPreviewUrl) {
      previewUrl.value = nextPreviewUrl;
    }
  },
  { immediate: true }
);

onMounted(async () => {
  // Fetch likes information when modal opens
  const likesInfo = await seedStore.fetchSeedLikesInfo(seedView.value.id);
  
  // Update the local seed with likes data
  const seedIndex = seedStore.nearbySeeds.findIndex(s => s.id === seedView.value.id);
  if (seedIndex !== -1) {
    seedStore.nearbySeeds[seedIndex] = {
      ...seedStore.nearbySeeds[seedIndex],
      likes_count: likesInfo.likesCount,
      is_liked_by_user: likesInfo.isLikedByUser,
    };
  }
});

const dismiss = () => {
  modalController.dismiss();
};

const handleAuthorClick = async () => {
  if (!seedView.value.user_id || navigatingToAuthor.value) return;

  navigatingToAuthor.value = true;

  try {
    // Own seed — go straight to own profile tab
    if (user.value?.id && seedView.value.user_id === user.value.id) {
      await modalController.dismiss();
      await router.push('/tabs/profile');
      return;
    }

    const { data, error } = await supabase
      .from('public_profiles')
      .select('handle')
      .eq('user_id', seedView.value.user_id)
      .maybeSingle<{ handle: string }>();

    if (error) throw error;

    if (!data?.handle) {
      const toast = await toastController.create({
        message: 'This author does not have a public profile yet.',
        duration: 2200,
        color: 'warning',
        position: 'top',
      });
      toast.present();
      return;
    }

    // Layer the profile sheet on top of the seed sheet
    const modal = await modalController.create({
      component: PublicProfileSheet,
      componentProps: { handle: data.handle },
      initialBreakpoint: 0.85,
      breakpoints: [0, 1],
      handle: true,
    });
    await modal.present();
  } catch {
    const toast = await toastController.create({
      message: 'Unable to open this profile right now.',
      duration: 2200,
      color: 'danger',
      position: 'top',
    });
    toast.present();
  } finally {
    navigatingToAuthor.value = false;
  }
};

const handleArtistClick = async () => {
  if (isLocked.value || !seedView.value.artist_name) return;

  await modalController.dismiss();
  await router.push({
    name: 'artist-profile',
    params: { artistName: seedView.value.artist_name },
    query: {
      artwork: seedView.value.album_art_url || '',
      track: seedView.value.track_name || '',
    },
  });
};

const handleCollect = async () => {
  if (isOwnSeedAuthor.value) {
    const toast = await toastController.create({
      message: 'You cannot harvest your own seed.',
      duration: 2200,
      color: 'warning',
      position: 'top',
    });
    toast.present();
    return;
  }

  if (!canCollect.value) {
    const toast = await toastController.create({
      message: `Move within ${SEED_PICKUP_RADIUS_METERS} m to collect this seed.`,
      duration: 2200,
      color: 'warning',
      position: 'top',
    });
    toast.present();
    return;
  }

  collecting.value = true;

  const result = await seedStore.collectSeed(seedView.value.id, seedView.value.user_id);

  collecting.value = false;

  if (result === 'collected') {
    collected.value = true;
    const toast = await toastController.create({
      message: `Added "${seedView.value.track_name}" to your collection.`,
      duration: 2000,
      color: 'success',
      position: 'top',
    });
    toast.present();
    return;
  }

  if (result === 'already') {
    collected.value = true;
    const toast = await toastController.create({
      message: 'You already collected this seed.',
      duration: 2000,
      color: 'warning',
      position: 'top',
    });
    toast.present();
    return;
  }

  if (result === 'own_seed') {
    const toast = await toastController.create({
      message: 'You cannot harvest your own seed.',
      duration: 2200,
      color: 'warning',
      position: 'top',
    });
    toast.present();
    return;
  }

  if (result === 'out_of_range') {
    const toast = await toastController.create({
      message: `Move within ${SEED_PICKUP_RADIUS_METERS} m to collect this seed.`,
      duration: 2200,
      color: 'warning',
      position: 'top',
    });
    toast.present();
    return;
  }

  const toast = await toastController.create({
    message: 'Failed to collect seed. Try again.',
    duration: 2000,
    color: 'danger',
    position: 'top',
  });
  toast.present();
};

const handleLike = async () => {
  liking.value = true;

  const result = await seedStore.likeSeed(seedView.value.id);

  liking.value = false;

  if (result === 'liked') {
    const toast = await toastController.create({
      message: `You loved "${seedView.value.track_name}"! 💚`,
      duration: 1500,
      color: 'success',
      position: 'top',
    });
    toast.present();
    return;
  }

  if (result === 'unliked') {
    const toast = await toastController.create({
      message: 'Removed from your favorites.',
      duration: 1500,
      color: 'warning',
      position: 'top',
    });
    toast.present();
    return;
  }

  const toast = await toastController.create({
    message: 'Failed to update like. Try again.',
    duration: 2000,
    color: 'danger',
    position: 'top',
  });
  toast.present();
};

const formatAge = (dateStr: string) => {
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
</script>

<style scoped>
ion-content {
  --background: var(--ss-bg);
}

.seed-info-content::part(scroll) {
  overscroll-behavior-y: contain;
}
</style>
