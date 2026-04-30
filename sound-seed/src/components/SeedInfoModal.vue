<template>
  <ion-content class="seed-info-content" :fullscreen="true">
    <div class="min-h-full bg-ss-bg pb-10 pt-6">
      <SeedInfoActionDock
        :collecting="collecting"
        :collected="collected"
        @collect="handleCollect"
        @jump-to-links="scrollToListen"
        @dismiss="dismiss"
      />

      <div class="px-3 pb-10">
        <div class="space-y-8">
          <SeedInfoDetailsSection
            :track-name="props.seed.track_name"
            :artist-name="props.seed.artist_name"
            :album-art-url="props.seed.album_art_url"
            :release-name="albumName"
          />

          <SeedInfoStatsSection
            :pick-ups="props.seed.pick_ups"
            :dropped-label="droppedLabel"
            :expiry-label="expiryLabel"
            :is-expiring-soon="isExpiringSoon"
          />

          <SeedInfoAboutSection
            v-if="props.seed.message"
            :message="props.seed.message"
            :caption="authorName"
            :avatar-url="authorAvatarUrl"
          />

          <div ref="listenAnchor">
            <SeedInfoListenSection :links="listenLinks" />
          </div>

          <SeedInfoPickupLocationSection
            v-if="pickupPreviewUrl"
            :image-url="pickupPreviewUrl"
          />
        </div>
      </div>
    </div>
  </ion-content>
</template>

<script setup lang="ts">
import { IonContent, modalController, toastController } from '@ionic/vue';
import { computed, onMounted, ref } from 'vue';
import SeedInfoAboutSection from '@/components/seed-info/SeedInfoAboutSection.vue';
import SeedInfoActionDock from '@/components/seed-info/SeedInfoActionDock.vue';
import SeedInfoDetailsSection from '@/components/seed-info/SeedInfoDetailsSection.vue';
import SeedInfoListenSection from '@/components/seed-info/SeedInfoListenSection.vue';
import SeedInfoPickupLocationSection from '@/components/seed-info/SeedInfoPickupLocationSection.vue';
import SeedInfoStatsSection from '@/components/seed-info/SeedInfoStatsSection.vue';
import { getTrackDetails } from '@/services/spotify';
import { useSeedStore } from '@/stores/seeds';

interface SeedInfoSeed {
  id: string;
  user_id?: string;
  spotify_track_id?: string;
  track_name: string;
  artist_name: string;
  album_art_url?: string;
  album_name?: string | null;
  author_display_name?: string | null;
  author_avatar_url?: string | null;
  message?: string;
  created_at: string;
  expires_at?: string;
  pick_ups?: number;
  location?: string;
}

const props = defineProps<{
  seed: SeedInfoSeed;
}>();

const seedStore = useSeedStore();
const collecting = ref(false);
const collected = ref(false);
const albumName = ref<string | null>(props.seed.album_name ?? null);
const listenAnchor = ref<HTMLElement | null>(null);
const authorName = computed(() => props.seed.author_display_name || 'Shared nearby');
const authorAvatarUrl = computed(() => props.seed.author_avatar_url || undefined);

const isExpiringSoon = computed(() => {
  if (!props.seed.expires_at) return false;
  const hoursLeft = (new Date(props.seed.expires_at).getTime() - Date.now()) / (1000 * 60 * 60);
  return hoursLeft < 24;
});

const droppedLabel = computed(() => formatAge(props.seed.created_at));
const expiryLabel = computed(() => formatExpiry(props.seed.expires_at));
const pickupPreviewUrl = computed(() => {
  if (!props.seed.location || !import.meta.env.VITE_MAPBOX_TOKEN) return '';

  const match = props.seed.location.match(/POINT\(([-\d.]+) ([-\d.]+)\)/);
  if (!match) return '';

  const longitude = match[1];
  const latitude = match[2];
  const overlay = `pin-s+1DB954(${longitude},${latitude})`;

  return `https://api.mapbox.com/styles/v1/quadralift/cme4nh21m01md01qp9u63bp9e/static/${overlay}/${longitude},${latitude},16.3,15,50/720x480@2x?access_token=${import.meta.env.VITE_MAPBOX_TOKEN}`;
});

const listenLinks = computed(() => {
  const searchQuery = encodeURIComponent(`${props.seed.track_name} ${props.seed.artist_name}`);
  const spotifyHref = props.seed.spotify_track_id
    ? `https://open.spotify.com/track/${props.seed.spotify_track_id}`
    : `https://open.spotify.com/search/${searchQuery}`;

  return [
    {
      key: 'spotify',
      label: 'Spotify',
      href: spotifyHref,
      subtitle: seedStore.autoCollectEnabled ? 'Auto gather is on' : 'Auto gather is off',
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

onMounted(async () => {
  if (albumName.value || !props.seed.spotify_track_id) return;

  try {
    const track = await getTrackDetails(props.seed.spotify_track_id);
    albumName.value = track?.album?.name || null;
  } catch {
    albumName.value = null;
  }
});

const dismiss = () => {
  modalController.dismiss();
};

const scrollToListen = () => {
  listenAnchor.value?.scrollIntoView({ behavior: 'smooth', block: 'start' });
};

const handleCollect = async () => {
  collecting.value = true;

  const result = await seedStore.collectSeed(props.seed.id);

  collecting.value = false;

  if (result === 'collected') {
    collected.value = true;
    const toast = await toastController.create({
      message: `Added "${props.seed.track_name}" to your collection.`,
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
