<template>
  <ion-content class="seed-info-content" :fullscreen="true">
    <div class="min-h-full bg-ss-bg pb-10 pt-6">
      <SeedInfoActionDock
        :collecting="collecting"
        :collected="collected"
        :can-collect="canCollect"
        :can-jump-to-links="!isLocked"
        :is-own-seed="isOwnSeedAuthor"
        @collect="handleCollect"
        @jump-to-links="scrollToListen"
        @dismiss="dismiss"
      />

      <div v-if="isLocked" class="px-3 pb-4">
        <div class="border border-ss-hairline bg-ss-surface px-4 py-4">
          <p class="text-[0.72rem] uppercase tracking-[0.12em] text-ss-text3">Hidden nearby seed</p>
          <p class="mt-2 text-[0.95rem] uppercase tracking-[0.1em] text-white">{{ distanceLabel || 'Seed nearby' }}</p>
          <p class="mt-2 text-[0.86rem] leading-6 text-ss-text2">{{ unlockLabel }}</p>
        </div>
      </div>

      <div class="px-3 pb-10">
        <div class="space-y-8">
          <SeedInfoDetailsSection
            :track-name="displayTrackName"
            :artist-name="displayArtistName"
            :album-art-url="displayAlbumArtUrl"
            :release-name="displayReleaseName"
            :preview-url="displayPreviewUrl"
            :preview-loading="showPreviewLoading"
            :can-request-preview="Boolean(!isLocked && seedView.spotify_track_id)"
            @request-preview="handlePreviewRequest"
          />

          <SeedInfoStatsSection
            :pick-ups="isLocked ? undefined : seedView.pick_ups"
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

          <div v-if="!isLocked" ref="listenAnchor">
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
import { computed, ref, watch } from 'vue';
import { useRouter } from 'vue-router';
import SeedInfoAboutSection from '@/components/seed-info/SeedInfoAboutSection.vue';
import SeedInfoActionDock from '@/components/seed-info/SeedInfoActionDock.vue';
import SeedInfoDetailsSection from '@/components/seed-info/SeedInfoDetailsSection.vue';
import SeedInfoListenSection from '@/components/seed-info/SeedInfoListenSection.vue';
import SeedInfoPickupLocationSection from '@/components/seed-info/SeedInfoPickupLocationSection.vue';
import SeedInfoStatsSection from '@/components/seed-info/SeedInfoStatsSection.vue';
import { getTrackDetails } from '@/services/spotify';
import { supabase } from '@/supabase';
import { useAuthStore } from '@/stores/auth';
import { SEED_PICKUP_RADIUS_METERS, useSeedStore } from '@/stores/seeds';

interface SeedInfoSeed {
  id: string;
  user_id?: string;
  spotify_track_id?: string;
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
const { nearbySeeds, autoCollectEnabled } = storeToRefs(seedStore);
const { user } = storeToRefs(authStore);
const collecting = ref(false);
const collected = ref(false);
const albumName = ref<string | null>(props.seed.album_name ?? null);
const previewUrl = ref<string | null>(props.seed.preview_url ?? null);
const listenAnchor = ref<HTMLElement | null>(null);
const trackDetailsLookupTrackId = ref<string | null>(null);
const navigatingToAuthor = ref(false);

const liveSeed = computed(() => nearbySeeds.value.find(seed => seed.id === props.seed.id));
const seedView = computed<SeedInfoSeed>(() => ({
  ...props.seed,
  ...(liveSeed.value || {}),
}));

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
const showPreviewLoading = computed(() => {
  return !isLocked.value
    && Boolean(seedView.value.spotify_track_id)
    && trackDetailsLookupTrackId.value === seedView.value.spotify_track_id
    && !previewUrl.value;
});
const authorName = computed(() => isLocked.value ? 'Hidden nearby' : seedView.value.author_display_name || 'Shared nearby');
const authorAvatarUrl = computed(() => isLocked.value ? undefined : seedView.value.author_avatar_url || undefined);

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

  const longitude = match[1];
  const latitude = match[2];
  const overlay = `pin-s+1DB954(${longitude},${latitude})`;

  return `https://api.mapbox.com/styles/v1/quadralift/cme4nh21m01md01qp9u63bp9e/static/${overlay}/${longitude},${latitude},16.3,15,50/720x480@2x?access_token=${import.meta.env.VITE_MAPBOX_TOKEN}`;
});

const listenLinks = computed(() => {
  const searchQuery = encodeURIComponent(`${seedView.value.track_name} ${seedView.value.artist_name}`);
  const spotifyHref = seedView.value.spotify_track_id
    ? `https://open.spotify.com/track/${seedView.value.spotify_track_id}`
    : `https://open.spotify.com/search/${searchQuery}`;

  return [
    {
      key: 'spotify',
      label: 'Spotify',
      href: spotifyHref,
      subtitle: autoCollectEnabled.value ? 'Auto gather is on' : 'Auto gather is off',
      platform: 'spotify' as const,
    },
    {
      key: 'youtube',
      label: 'YouTube',
      href: `https://www.youtube.com/results?search_query=${searchQuery}`,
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

type TrackDetailsStatus = 'loaded' | 'missing_preview' | 'link_required' | 'auth_expired' | 'error';

const ensureTrackDetails = async (trackId: string): Promise<TrackDetailsStatus> => {
  if (trackDetailsLookupTrackId.value === trackId) {
    return previewUrl.value ? 'loaded' : 'error';
  }

  trackDetailsLookupTrackId.value = trackId;

  try {
    const track = await getTrackDetails(trackId);
    albumName.value = track?.album?.name || null;
    previewUrl.value = track?.preview_url || null;
    return track?.preview_url ? 'loaded' : 'missing_preview';
  } catch (error: any) {
    if (!albumName.value) {
      albumName.value = null;
    }

    previewUrl.value = null;

    if (error?.message === 'SPOTIFY_LINK_REQUIRED') {
      return 'link_required';
    }

    if (error?.message === 'SPOTIFY_AUTH_EXPIRED') {
      return 'auth_expired';
    }

    return 'error';
  } finally {
    if (trackDetailsLookupTrackId.value === trackId) {
      trackDetailsLookupTrackId.value = null;
    }
  }
};

watch(
  () => [seedView.value.album_name, seedView.value.preview_url, seedView.value.spotify_track_id, isLocked.value] as const,
  ([nextAlbumName, nextPreviewUrl, nextTrackId, locked]) => {
    if (nextAlbumName) {
      albumName.value = nextAlbumName;
    }

    if (nextPreviewUrl) {
      previewUrl.value = nextPreviewUrl;
    }

    if (!locked && nextTrackId && (!nextAlbumName || !nextPreviewUrl)) {
      void ensureTrackDetails(nextTrackId);
    }
  },
  { immediate: true }
);

const handlePreviewRequest = async () => {
  const trackId = seedView.value.spotify_track_id;
  if (!trackId || isLocked.value) return;

  const status = await ensureTrackDetails(trackId);
  if (status === 'loaded') return;

  const message = status === 'missing_preview'
    ? 'No sample preview is available for this track.'
    : status === 'link_required'
      ? 'Link Spotify in setup to load song samples for older seeds.'
      : status === 'auth_expired'
        ? 'Spotify access expired. Reconnect Spotify to load song samples.'
        : 'Unable to load this song sample right now.';

  const toast = await toastController.create({
    message,
    duration: 2400,
    color: status === 'error' ? 'danger' : 'warning',
    position: 'top',
  });

  toast.present();
};

const dismiss = () => {
  modalController.dismiss();
};

const handleAuthorClick = async () => {
  if (!seedView.value.user_id || navigatingToAuthor.value) return;

  navigatingToAuthor.value = true;

  try {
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

    await modalController.dismiss();
    await router.push(`/u/${data.handle}`);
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

const scrollToListen = () => {
  if (isLocked.value) return;
  listenAnchor.value?.scrollIntoView({ behavior: 'smooth', block: 'start' });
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
</style>
