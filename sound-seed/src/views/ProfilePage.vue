<template>
  <ion-page>
    <ion-content :fullscreen="true" :style="{ '--background': 'var(--ss-bg)' }">
      <div class="relative min-h-full bg-ss-bg px-[10px] pt-6 pb-[120px] sm:px-3">
        <button
          v-if="showBackToMapAction"
          class="absolute left-[10px] top-6 z-[20] inline-flex min-h-[42px] items-center justify-center gap-2 border border-ss-hairline bg-[rgba(14,12,12,0.88)] px-4 text-ss-text shadow-[0_12px_30px_rgba(0,0,0,0.22)] transition duration-150 active:scale-[0.98] sm:left-3"
          type="button"
          @click="handleBackToMap"
        >
          <ion-icon :icon="arrowBackOutline" />
          <span>Back to map</span>
        </button>

        <div class="mx-auto flex max-w-[720px] flex-col gap-6 sm:gap-7">
          <div v-if="isLoading" class="text-[0.9rem] text-ss-text2">Loading profile...</div>

          <template v-else-if="activeProfile">
            <section class="-mx-[10px] -mt-6 space-y-4 sm:-mx-3">
              <div class="relative overflow-hidden ">
                <div
                  class="relative h-[196px] overflow-hidden"
                  style="background: linear-gradient(180deg, #95a087 0%, #20231f 48%, #0e0c0c 100%);"
                >
                  <img v-if="activeProfile.banner_url" :src="activeProfile.banner_url" alt="Profile banner" class="block h-full w-full object-cover" />
                  <div
                    v-else
                    class="absolute inset-0"
                    style="background: linear-gradient(180deg, rgba(172, 186, 151, 0.8), rgba(52, 57, 52, 0.54) 36%, rgba(14, 12, 12, 0.92));"
                  ></div>
                  <div
                    class="absolute inset-0"
                    style="background: linear-gradient(180deg, rgba(14, 12, 12, 0.08), rgba(14, 12, 12, 0.72));"
                  ></div>
                </div>

                <div class="relative z-[1] -mt-[50px] px-4 pb-[18px]">
                  <div class="flex items-end justify-between gap-3 sm:gap-4">
                    <div class="relative z-[2] h-24 w-24 shrink-0 border-4 border-ss-surface bg-ss-surface shadow-[0_10px_28px_rgba(0,0,0,0.28)] sm:h-[108px] sm:w-[108px]">
                      <img v-if="activeProfile.avatar_url" :src="activeProfile.avatar_url" alt="Profile avatar" class="block h-full w-full object-cover" />
                      <div v-else class="flex h-full w-full items-center justify-center text-2xl font-bold text-white sm:text-[2rem]">{{ initials }}</div>
                    </div>

                    <div class="ml-auto flex flex-nowrap items-center justify-end gap-2.5 pb-6 sm:pb-3">
                      <button
                        v-if="showSettingsAction"
                        class="inline-flex h-[42px] w-[42px] items-center justify-center border border-ss-hairline bg-ss-surface text-ss-text transition duration-150 active:scale-[0.98]"
                        type="button"
                        @click="router.push('/tabs/account')"
                      >
                        <ion-icon :icon="settingsOutline" />
                      </button>

                      <button
                        class="h-[42px] min-w-[110px] border border-[#f6f2f2] bg-[#f6f2f2] px-[14px] text-[0.98rem] font-semibold text-[#090707] transition duration-150 active:scale-[0.98] disabled:opacity-70 sm:min-w-[126px] sm:px-[18px]"
                        type="button"
                        :disabled="isFollowBusy"
                        @click="handlePrimaryAction"
                      >
                        {{ primaryActionLabel }}
                      </button>
                    </div>
                  </div>

                  <div class="mt-4">
                    <BaseHeader
                      :title="activeProfile.display_name"
                      as="div"
                      font-size="34px"
                      icon-size="14px"
                      gap="0.8rem"
                      letter-spacing="-0.05em"
                      title-class="normal-case font-medium text-white leading-[0.94]"
                      icon-class="text-ss-text3"
                    />

                    <p class="mt-2.5 text-[0.98rem] text-ss-text2">@{{ activeProfile.handle }}</p>
                    <p v-if="activeProfile.status_text" class="mt-4 max-w-[38rem] text-[0.94rem] leading-[1.65] text-[#dadada]">{{ activeProfile.status_text }}</p>
                    <p class="mt-3 max-w-[38rem] text-[0.98rem] leading-[1.65] text-[#dadada]">{{ profileDescription }}</p>

                    <div class="mt-[18px] flex flex-wrap gap-[18px]">
                      <span v-for="metric in metrics" :key="metric.label" class="text-[0.98rem] text-[#dadada]">
                        <strong class="mr-1.5 text-[1.08rem] font-bold text-white">{{ metric.value }}</strong>
                        {{ metric.label }}
                      </span>
                    </div>

                    <div class="mt-[14px] flex flex-wrap gap-[18px]">
                      <span class="inline-flex items-center gap-2 text-[0.84rem] text-ss-text2">
                        <ion-icon :icon="calendarOutline" />
                        Joined {{ joinedLabel }}
                      </span>
                    </div>
                  </div>
                </div>
              </div>
            </section>

            <section class="space-y-4">
              <BaseHeader title="FAVOURITE ALBUMS" />
              <BaseModule padding="p-4 sm:p-5" surface-class="bg-ss-surface" border-class="border-ss-hairline">
                <div v-if="favoriteAlbums.length === 0" class="text-[0.9rem] text-ss-text2">No favourite albums added yet.</div>

                <div v-else class="grid grid-cols-5 gap-2.5">
                  <div v-for="album in favoriteAlbums" :key="album.key" class="min-w-0">
                    <div class="relative aspect-square w-full overflow-hidden border border-ss-hairline bg-white/[0.04]">
                      <img v-if="album.artUrl" :src="album.artUrl" :alt="album.title" class="h-full w-full object-cover" />
                      <div v-else class="flex h-full w-full items-center justify-center text-[1.2rem] font-bold text-white">{{ album.title.slice(0, 2).toUpperCase() }}</div>
                    </div>
                    <p class="mt-2 hidden truncate text-[0.74rem] text-white sm:block">{{ album.title }}</p>
                    <p class="mt-2 hidden truncate text-[0.7rem] text-ss-text2 sm:block">{{ album.subtitle }}</p>
                  </div>
                </div>
              </BaseModule>
            </section>

            <section class="space-y-4">
              <BaseHeader title="POPULAR SEEDS" />
              <BaseModule padding="p-4 sm:p-5" surface-class="bg-ss-surface" border-class="border-ss-hairline">
                <div v-if="popularSeeds.length === 0" class="text-[0.9rem] text-ss-text2">Plant seeds to build your public showcase.</div>

                <div v-else class="grid grid-cols-5 gap-2.5">
                  <div v-for="seed in popularSeeds" :key="seed.key" class="min-w-0">
                    <div class="relative aspect-square w-full overflow-hidden border border-ss-hairline bg-white/[0.04]">
                      <img v-if="seed.artUrl" :src="seed.artUrl" :alt="seed.title" class="h-full w-full object-cover" />
                      <div v-else class="flex h-full w-full items-center justify-center text-[1.2rem] font-bold text-white">{{ seed.title.slice(0, 2).toUpperCase() }}</div>
                      <span class="absolute bottom-0 right-0 border border-ss-hairline bg-[rgba(14,12,12,0.9)] px-1 py-0.5 text-[0.65rem] text-white">{{ formatNumber(seed.pickups) }}</span>
                    </div>
                    <p class="mt-2 hidden truncate text-[0.74rem] text-white sm:block">{{ seed.title }}</p>
                    <p class="mt-2 hidden truncate text-[0.7rem] text-ss-text2 sm:block">{{ seed.subtitle }}</p>
                  </div>
                </div>
              </BaseModule>
            </section>

            <section class="space-y-4">
              <BaseHeader
                title="Activity"
                as="div"
                font-size="18px"
                icon-size="14px"
                gap="0.8rem"
                letter-spacing="0"
                title-class="normal-case font-medium text-white"
                icon-class="text-ss-text3"
              />
              <p class="-mt-2.5 text-[0.84rem] text-ss-text2">Last 180 days</p>
              <BaseModule padding="p-4 sm:p-5" surface-class="bg-ss-surface" border-class="border-ss-hairline">
                <div v-if="!hasActivity" class="text-[0.9rem] text-ss-text2">No planting activity in the last six months.</div>

                <div v-else>
                  <svg class="block h-[220px] w-full" viewBox="0 0 640 240" preserveAspectRatio="none" aria-hidden="true">
                    <line
                      v-for="line in chartGridLines"
                      :key="line"
                      x1="0"
                      :y1="line"
                      x2="640"
                      :y2="line"
                      stroke="rgba(255, 255, 255, 0.18)"
                      stroke-width="1"
                    />
                    <path
                      :d="chartPath"
                      fill="none"
                      stroke="#08c5c3"
                      stroke-width="4"
                      stroke-linecap="round"
                      stroke-linejoin="round"
                    />
                    <circle v-for="point in chartPoints" :key="point.label" :cx="point.x" :cy="point.y" r="6" fill="#08c5c3" />
                  </svg>

                  <div class="mt-2.5 grid grid-cols-6 gap-2 text-[0.78rem] text-ss-text3">
                    <span v-for="point in activityPoints" :key="`label-${point.label}`">{{ point.label }}</span>
                  </div>
                </div>
              </BaseModule>
            </section>
          </template>

          <BaseModule v-else padding="p-4 sm:p-5" surface-class="bg-ss-surface" border-class="border-ss-hairline">
            <p class="text-white font-medium">Profile unavailable</p>
            <p class="mt-2 text-sm text-ss-text2">{{ viewError || 'This profile could not be found.' }}</p>
          </BaseModule>
        </div>
      </div>
    </ion-content>
  </ion-page>
</template>

<script setup lang="ts">
import { IonContent, IonIcon, IonPage, toastController } from '@ionic/vue';
import { arrowBackOutline, calendarOutline, settingsOutline } from 'ionicons/icons';
import { storeToRefs } from 'pinia';
import { computed, ref, watch } from 'vue';
import { useRoute, useRouter } from 'vue-router';
import BaseHeader from '@/components/base/BaseHeader.vue';
import BaseModule from '@/components/base/BaseModule.vue';
import { supabase } from '@/supabase';
import { useAuthStore } from '@/stores/auth';
import type { FavoriteAlbumEntry, ProfileSocialStats, PublicProfile } from '@/types/account';

type SeedSnapshot = {
  id: string;
  track_name: string;
  artist_name: string;
  album_art_url: string | null;
  created_at: string;
  pick_ups?: number | null;
};

type GalleryItem = {
  key: string;
  title: string;
  subtitle: string;
  artUrl: string | null;
  pickups: number;
};

type ActivityPoint = {
  label: string;
  count: number;
};

const CHART_WIDTH = 640;
const CHART_HEIGHT = 240;
const CHART_PADDING_X = 18;
const CHART_PADDING_TOP = 20;
const CHART_PADDING_BOTTOM = 34;

const authStore = useAuthStore();
const route = useRoute();
const router = useRouter();

const { publicProfile, user } = storeToRefs(authStore);

const previewProfile = ref<PublicProfile | null>(null);
const isLoading = ref(true);
const isFollowBusy = ref(false);
const viewError = ref('');
const profileStats = ref({ planted: 0, pickups: 0 });
const socialStats = ref<ProfileSocialStats>({
  follower_count: 0,
  following_count: 0,
  is_following: false,
});
const popularSeeds = ref<GalleryItem[]>([]);
const activityPoints = ref<ActivityPoint[]>([]);

const isPublicProfileRoute = computed(() => route.path.startsWith('/u/'));
const isOwnerView = computed(() => !isPublicProfileRoute.value);
const activeProfile = computed(() => (isOwnerView.value ? publicProfile.value : previewProfile.value));
const isSelfProfile = computed(() => Boolean(user.value?.id && activeProfile.value?.user_id === user.value.id));
const showBackToMapAction = computed(() => isPublicProfileRoute.value && !isSelfProfile.value);
const showSettingsAction = computed(() => isOwnerView.value || isSelfProfile.value);
const favoriteAlbums = computed(() => (activeProfile.value?.favorite_albums || []).map((album: FavoriteAlbumEntry, index) => ({
  key: `${album.album_name}-${album.artist_name}-${index}`,
  title: album.album_name,
  subtitle: album.artist_name,
  artUrl: album.album_art_url,
})));
const joinedLabel = computed(() => {
  const value = activeProfile.value?.joined_at || activeProfile.value?.created_at;
  if (!value) return 'recently';

  return new Date(value).toLocaleDateString('en-US', {
    month: 'long',
    year: 'numeric',
  });
});
const initials = computed(() => (activeProfile.value?.display_name || 'SoundSeed')
  .split(' ')
  .filter(Boolean)
  .slice(0, 2)
  .map(part => part[0]?.toUpperCase())
  .join('') || 'SS');
const primaryActionLabel = computed(() => {
  if (isOwnerView.value || isSelfProfile.value) {
    return 'Edit Profile';
  }

  if (isFollowBusy.value) {
    return socialStats.value.is_following ? 'Updating...' : 'Following...';
  }

  return socialStats.value.is_following ? 'Following' : 'Follow';
});
const profileDescription = computed(() => {
  if (activeProfile.value?.bio) {
    return activeProfile.value.bio;
  }

  return isOwnerView.value || isSelfProfile.value
    ? 'Add a public description that explains your listening taste and what people should expect from your profile.'
    : 'No public description yet.';
});
const metrics = computed(() => [
  { label: 'Following', value: formatNumber(socialStats.value.following_count) },
  { label: 'Followers', value: formatNumber(socialStats.value.follower_count) },
  { label: 'Planted', value: formatNumber(profileStats.value.planted) },
]);
const hasActivity = computed(() => activityPoints.value.some(point => point.count > 0));
const chartPoints = computed(() => {
  const points = activityPoints.value;
  if (points.length === 0) return [] as Array<{ x: number; y: number; label: string }>;

  const maxCount = Math.max(1, ...points.map(point => point.count));
  const usableWidth = CHART_WIDTH - CHART_PADDING_X * 2;
  const usableHeight = CHART_HEIGHT - CHART_PADDING_TOP - CHART_PADDING_BOTTOM;

  return points.map((point, index) => ({
    x: CHART_PADDING_X + (points.length === 1 ? usableWidth / 2 : (usableWidth / (points.length - 1)) * index),
    y: CHART_PADDING_TOP + usableHeight - ((point.count / maxCount) * usableHeight),
    label: point.label,
  }));
});
const chartPath = computed(() => chartPoints.value
  .map((point, index) => `${index === 0 ? 'M' : 'L'} ${point.x} ${point.y}`)
  .join(' '));
const chartGridLines = computed(() => {
  const usableHeight = CHART_HEIGHT - CHART_PADDING_TOP - CHART_PADDING_BOTTOM;
  return [0, 1, 2, 3].map(index => CHART_PADDING_TOP + ((usableHeight / 3) * index));
});

const showToast = async (message: string, color: 'success' | 'warning' | 'danger' = 'warning') => {
  const toast = await toastController.create({
    message,
    duration: 2400,
    color,
    position: 'top',
  });

  await toast.present();
};

const buildPopularSeeds = (seeds: SeedSnapshot[]) => {
  return [...seeds]
    .sort((left, right) => (right.pick_ups || 0) - (left.pick_ups || 0) || new Date(right.created_at).getTime() - new Date(left.created_at).getTime())
    .slice(0, 5)
    .map(seed => ({
      key: seed.id,
      title: seed.track_name,
      subtitle: seed.artist_name,
      artUrl: seed.album_art_url || null,
      pickups: seed.pick_ups || 0,
    }));
};

const buildActivityPoints = (seeds: SeedSnapshot[]) => {
  const points: ActivityPoint[] = [];
  const now = new Date();

  for (let index = 5; index >= 0; index -= 1) {
    const monthDate = new Date(now.getFullYear(), now.getMonth() - index, 1);
    const nextMonth = new Date(now.getFullYear(), now.getMonth() - index + 1, 1);
    const count = seeds.filter(seed => {
      const createdAt = new Date(seed.created_at);
      return createdAt >= monthDate && createdAt < nextMonth;
    }).length;

    points.push({
      label: monthDate.toLocaleDateString('en-US', { month: 'short' }),
      count,
    });
  }

  return points;
};

const resetShowcase = () => {
  profileStats.value = { planted: 0, pickups: 0 };
  popularSeeds.value = [];
  activityPoints.value = buildActivityPoints([]);
};

const resetSocialStats = () => {
  socialStats.value = {
    follower_count: 0,
    following_count: 0,
    is_following: false,
  };
};

const loadSocialStats = async (profileUserId?: string) => {
  resetSocialStats();
  if (!profileUserId) return;

  try {
    socialStats.value = await authStore.getProfileSocialStats(profileUserId);
  } catch {
    resetSocialStats();
  }
};

const loadShowcase = async (profileUserId?: string) => {
  resetShowcase();
  if (!profileUserId) return;

  try {
    const { data, error } = await supabase
      .from('seeds')
      .select('id, track_name, artist_name, album_art_url, created_at')
      .eq('user_id', profileUserId)
      .order('created_at', { ascending: false });

    if (error) {
      return;
    }

    const seeds = (data || []) as SeedSnapshot[];
    const seedIds = seeds.map(seed => seed.id);
    let pickupCounts = new Map<string, number>();

    if (seedIds.length > 0) {
      const { data: collectionsData, error: collectionsError } = await supabase
        .from('collections')
        .select('seed_id')
        .in('seed_id', seedIds);

      if (!collectionsError) {
        pickupCounts = (collectionsData || []).reduce((counts, collection: { seed_id: string | null }) => {
          if (!collection.seed_id) return counts;

          counts.set(collection.seed_id, (counts.get(collection.seed_id) || 0) + 1);
          return counts;
        }, new Map<string, number>());
      }
    }

    const seedsWithPickups = seeds.map(seed => ({
      ...seed,
      pick_ups: pickupCounts.get(seed.id) || 0,
    }));

    profileStats.value = {
      planted: seedsWithPickups.length,
      pickups: seedsWithPickups.reduce((sum, seed) => sum + (seed.pick_ups || 0), 0),
    };
    popularSeeds.value = buildPopularSeeds(seedsWithPickups);
    activityPoints.value = buildActivityPoints(seedsWithPickups);
  } catch {
    resetShowcase();
  }
};

const loadView = async () => {
  isLoading.value = true;
  viewError.value = '';

  try {
    if (isOwnerView.value) {
      await authStore.refreshPublicProfile();
      previewProfile.value = null;
      await Promise.all([
        loadShowcase(publicProfile.value?.user_id),
        loadSocialStats(publicProfile.value?.user_id),
      ]);
    } else {
      const handle = typeof route.params.handle === 'string' ? route.params.handle : '';
      if (!handle) {
        previewProfile.value = null;
        viewError.value = 'This profile link is missing a handle.';
      } else {
        previewProfile.value = await authStore.getPublicProfileByHandle(handle);
        if (!previewProfile.value) {
          viewError.value = 'No public profile matches that handle yet.';
        }

        await Promise.all([
          loadShowcase(previewProfile.value?.user_id),
          loadSocialStats(previewProfile.value?.user_id),
        ]);
      }
    }
  } catch (error: any) {
    viewError.value = error?.message || 'Unable to load this profile right now.';
  } finally {
    isLoading.value = false;
  }
};

const handlePrimaryAction = async () => {
  if (isOwnerView.value || isSelfProfile.value) {
    router.push('/profile/edit');
    return;
  }

  const profileUserId = activeProfile.value?.user_id;
  if (!profileUserId) return;

  if (!user.value) {
    router.push('/auth/login');
    return;
  }

  isFollowBusy.value = true;

  try {
    socialStats.value = socialStats.value.is_following
      ? await authStore.unfollowProfile(profileUserId)
      : await authStore.followProfile(profileUserId);
  } catch (error: any) {
    await showToast(error?.message || 'Unable to update follow status right now.', 'danger');
  } finally {
    isFollowBusy.value = false;
  }
};

const handleBackToMap = () => {
  router.push('/tabs/tab1');
};

const formatNumber = (value: number) => value.toLocaleString('en-US');

watch(() => route.fullPath, () => {
  loadView();
}, { immediate: true });
</script>