<template>
  <ion-page>
    <ion-content :fullscreen="true" :style="{ '--background': 'var(--ss-bg)' }">
      <div class="min-h-full bg-ss-bg px-[10px] pt-6 pb-[120px] sm:px-3">
        <div class="mx-auto flex max-w-[720px] flex-col gap-6 sm:gap-7">
          <div class="flex items-center justify-between gap-3">
            <button
              class="inline-flex min-h-[42px] items-center justify-center gap-2 border border-ss-hairline bg-ss-surface px-4 text-ss-text transition duration-150 active:scale-[0.98] disabled:opacity-70"
              type="button"
              @click="router.push('/tabs/profile')"
            >
              <ion-icon :icon="arrowBackOutline" />
              <span>Back</span>
            </button>

            <button
              class="inline-flex min-h-[42px] items-center justify-center gap-2 border border-[#f6f2f2] bg-[#f6f2f2] px-4 font-semibold text-[#090707] transition duration-150 active:scale-[0.98] disabled:opacity-70"
              type="button"
              :disabled="isSaving || isLoading"
              @click="saveProfile"
            >
              {{ isSaving ? 'Saving...' : 'Save' }}
            </button>
          </div>

          <div v-if="isLoading" class="text-[0.9rem] text-ss-text2">Loading public profile editor...</div>

          <template v-else>
            <section class="space-y-4">
              <BaseHeader title="PROFILE PREVIEW" />
              <BaseModule padding="p-0" surface-class="bg-ss-surface" border-class="border-ss-hairline" :overflow-hidden="true">
                <div class="relative">
                  <div
                    class="relative h-[188px] overflow-hidden"
                    style="background: linear-gradient(180deg, #95a087 0%, #20231f 48%, #0e0c0c 100%);"
                  >
                    <img v-if="previewProfile.banner_url" :src="previewProfile.banner_url" alt="Profile banner preview" class="block h-full w-full object-cover" />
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
                    <div class="flex flex-col gap-3 sm:flex-row sm:items-end sm:justify-between sm:gap-4">
                      <div class="relative z-[2] h-24 w-24 border-4 border-ss-surface bg-ss-surface shadow-[0_10px_28px_rgba(0,0,0,0.28)] sm:h-[108px] sm:w-[108px]">
                        <img v-if="previewProfile.avatar_url" :src="previewProfile.avatar_url" alt="Profile avatar preview" class="block h-full w-full object-cover" />
                        <div v-else class="flex h-full w-full items-center justify-center text-2xl font-bold text-white sm:text-[2rem]">{{ initials }}</div>
                      </div>
                    </div>

                    <div class="mt-4">
                      <div class="text-2xl">{{ previewProfile.display_name}}</div>

                      <p class="text-[0.98rem] text-ss-text2">@{{ previewProfile.handle }}</p>
                      <p v-if="previewProfile.status_text" class="mt-4 max-w-[38rem] text-[0.94rem] leading-[1.65] text-ss-text2">{{ previewProfile.status_text }}</p>
                    </div>
                  </div>
                </div>
              </BaseModule>
            </section>

            <section class="space-y-4">
              <BaseHeader title="IDENTITY" />
              <BaseModule padding="p-4 sm:p-5" surface-class="bg-ss-surface" border-class="border-ss-hairline">
                <div class="grid grid-cols-1 gap-3.5 sm:grid-cols-2">
                  <label class="flex flex-col gap-2 sm:col-span-2">
                    <span class="text-[0.72rem] uppercase tracking-[0.12em] text-ss-text3">Display name</span>
                    <input v-model="form.displayName" class="w-full border border-ss-hairline bg-white/[0.03] px-[14px] py-3 text-ss-text outline-none transition duration-150 focus:border-white/20" type="text" maxlength="48" placeholder="How SoundSeed should show you" />
                  </label>

                  <label class="flex flex-col gap-2">
                    <span class="text-[0.72rem] uppercase tracking-[0.12em] text-ss-text3">Handle</span>
                    <div class="flex items-center border border-ss-hairline bg-white/[0.03]">
                      <span class="pl-[14px] text-ss-text3">@</span>
                      <input v-model="form.handle" class="w-full bg-transparent px-[14px] py-3 text-ss-text outline-none" type="text" maxlength="32" placeholder="soundseed-handle" />
                    </div>
                  </label>

                  <label class="flex flex-col gap-2">
                    <span class="text-[0.72rem] uppercase tracking-[0.12em] text-ss-text3">Status</span>
                    <input v-model="form.statusText" class="w-full border border-ss-hairline bg-white/[0.03] px-[14px] py-3 text-ss-text outline-none transition duration-150 focus:border-white/20" type="text" maxlength="80" placeholder="A short one-line public status" />
                  </label>
                </div>
              </BaseModule>
            </section>

            <section class="space-y-4">
              <BaseHeader title="BIO" />
              <BaseModule padding="p-4 sm:p-5" surface-class="bg-ss-surface" border-class="border-ss-hairline">
                <label class="flex flex-col gap-2">
                  <span class="text-[0.72rem] uppercase tracking-[0.12em] text-ss-text3">Description</span>
                  <textarea v-model="form.bio" class="min-h-[150px] w-full resize-y border border-ss-hairline bg-white/[0.03] px-[14px] py-3 text-ss-text outline-none transition duration-150 focus:border-white/20" rows="5" maxlength="280" placeholder="Describe your taste, what you plant, or the vibe people should expect from your profile."></textarea>
                </label>
              </BaseModule>
            </section>

            <section class="space-y-4">
              <BaseHeader title="VISUALS" />
              <BaseModule padding="p-4 sm:p-5" surface-class="bg-ss-surface" border-class="border-ss-hairline">
                <div class="flex flex-col gap-3.5 sm:flex-row">
                  <div class="flex flex-1 gap-3.5 border border-ss-hairline bg-white/[0.03] p-[14px]">
                    <div class="h-24 w-24 overflow-hidden border border-ss-hairline bg-white/[0.04]">
                      <img v-if="previewProfile.avatar_url" :src="previewProfile.avatar_url" alt="Avatar preview" class="h-full w-full object-cover" />
                      <div v-else class="flex h-full w-full items-center justify-center text-[1.7rem] font-bold text-white">{{ initials }}</div>
                    </div>
                    <div class="flex flex-col gap-2">
                      <div>
                        <p class="text-[0.72rem] uppercase tracking-[0.12em] text-ss-text3">Avatar image</p>
                      </div>
                      <button
                        class="inline-flex min-h-[42px] items-center justify-center gap-2 border border-ss-hairline bg-ss-surface px-4 text-ss-text transition duration-150 active:scale-[0.98] disabled:opacity-70"
                        type="button"
                        :disabled="isUploadingAvatar"
                        @click="triggerMediaPicker('avatar')"
                      >
                        <ion-icon :icon="imageOutline" />
                        <span>{{ isUploadingAvatar ? 'Uploading...' : 'Choose from library' }}</span>
                      </button>
                    </div>
                    <input ref="avatarFileInput" class="hidden" type="file" accept="image/png,image/jpeg,image/webp,image/gif" @change="handleMediaInput($event, 'avatar')" />
                  </div>

                  <div class="flex flex-1 flex-col gap-3.5 border border-ss-hairline bg-white/[0.03] p-[14px]">
                    <div class="aspect-[2.4/1] w-full overflow-hidden border border-ss-hairline bg-white/[0.04]">
                      <img v-if="previewProfile.banner_url" :src="previewProfile.banner_url" alt="Banner preview" class="h-full w-full object-cover" />
                      <div v-else class="flex h-full w-full items-center justify-center text-[0.9rem] uppercase tracking-[0.16em] text-white">Banner</div>
                    </div>
                    <div>
                      <p class="text-[0.72rem] uppercase tracking-[0.12em] text-ss-text3">Banner image</p>
                    </div>
                    <button
                      class="inline-flex min-h-[42px] items-center justify-center gap-2 border border-ss-hairline bg-ss-surface px-4 text-ss-text transition duration-150 active:scale-[0.98] disabled:opacity-70"
                      type="button"
                      :disabled="isUploadingBanner"
                      @click="triggerMediaPicker('banner')"
                    >
                      <ion-icon :icon="imageOutline" />
                      <span>{{ isUploadingBanner ? 'Uploading...' : 'Choose from library' }}</span>
                    </button>
                    <input ref="bannerFileInput" class="hidden" type="file" accept="image/png,image/jpeg,image/webp,image/gif" @change="handleMediaInput($event, 'banner')" />
                  </div>
                </div>
              </BaseModule>
            </section>

            <section class="space-y-4">
              <BaseHeader title="FAVOURITE ALBUMS" />
              <BaseModule padding="p-4 sm:p-5" surface-class="bg-ss-surface" border-class="border-ss-hairline">
                <p class="text-[0.86rem] leading-[1.6] text-ss-text2">Use the same Spotify search flow as seed planting. Select up to five albums.</p>

                <div class="relative mt-4">
                  <ion-searchbar
                    class="m-0 border border-ss-hairline"
                    style="--background: rgba(9, 7, 7, 0.92); --border-radius: 0; --box-shadow: none; --clear-button-color: #f5f0ee; --color: #f5f0ee; --icon-color: #8f8a86; --placeholder-color: #8f8a86; --placeholder-opacity: 1; --padding-start: 12px; --padding-end: 88px;"
                    placeholder="Search an album to feature..."
                    :value="albumQuery"
                    :debounce="0"
                    @ionInput="handleAlbumSearchInput"
                    @ionClear="clearAlbumSearch"
                  />

                  <div
                    v-if="albumQuery.trim().length > 1"
                    class="absolute right-3 top-1/2 -translate-y-1/2 border border-white/10 bg-black/50 px-2 py-1 text-[0.62rem] uppercase tracking-[0.18em] text-ss-text3"
                    :class="isSearchingAlbums ? 'text-ss-green' : ''"
                  >
                    {{ isSearchingAlbums ? 'Searching' : favoriteAlbumCount >= 5 ? 'Max reached' : albumResults.length ? `${albumResults.length} found` : hasSearchedAlbums ? 'No match' : 'Ready' }}
                  </div>
                </div>

                <Transition
                  enter-active-class="transition duration-200 ease-out"
                  leave-active-class="transition duration-200 ease-in"
                  enter-from-class="-translate-y-2 opacity-0"
                  leave-to-class="-translate-y-2 opacity-0"
                >
                  <div v-if="showAlbumResultsPanel" class="mt-2.5">
                    <BaseAlbumList
                      :albums="albumResults"
                      :loading="isSearchingAlbums"
                      :query="albumQuery.trim()"
                      :has-searched="hasSearchedAlbums"
                      :error="albumSearchError"
                      @select="handleSelectAlbum"
                    />
                  </div>
                </Transition>

                <div class="mt-4 flex flex-col gap-2.5">
                  <div v-if="form.favoriteAlbums.length === 0" class="text-[0.86rem] leading-[1.6] text-ss-text2">No favourite albums selected yet.</div>

                  <button
                    v-for="(album, index) in form.favoriteAlbums"
                    :key="`${album.album_name}-${album.artist_name}-${index}`"
                    type="button"
                    class="flex w-full items-center gap-3 border border-ss-hairline bg-white/[0.03] p-3 text-left transition duration-150 active:scale-[0.98]"
                    @click="removeFavoriteAlbum(index)"
                  >
                    <div class="h-14 w-14 shrink-0 overflow-hidden border border-ss-hairline bg-white/[0.04]">
                      <img v-if="album.album_art_url" :src="album.album_art_url" :alt="album.album_name" class="h-full w-full object-cover" />
                      <div v-else class="flex h-full w-full items-center justify-center text-sm font-bold text-white">{{ album.album_name.slice(0, 2).toUpperCase() }}</div>
                    </div>
                    <div class="min-w-0 flex-1">
                      <p class="truncate text-[0.85rem] text-white">{{ album.album_name }}</p>
                      <p class="mt-1 truncate text-[0.76rem] text-ss-text2">{{ album.artist_name }}</p>
                    </div>
                    <ion-icon :icon="closeOutline" class="shrink-0 text-base text-ss-text3" />
                  </button>
                </div>
              </BaseModule>
            </section>

            <section v-if="saveSuccess || saveError" class="space-y-4">
              <BaseHeader title="PUBLISH" />
              <BaseModule padding="p-4 sm:p-5" surface-class="bg-ss-surface" border-class="border-ss-hairline">
                <p v-if="saveError" class="mt-1.5 text-[0.86rem] leading-[1.6] text-[#fda4af]">{{ saveError }}</p>
                <p v-else-if="saveSuccess" class="mt-1.5 text-[0.86rem] leading-[1.6] text-ss-green">{{ saveSuccess }}</p>
              </BaseModule>
            </section>
          </template>
        </div>
      </div>
    </ion-content>
  </ion-page>
</template>

<script setup lang="ts">
import { IonContent, IonIcon, IonPage, IonSearchbar, toastController } from '@ionic/vue';
import { arrowBackOutline, closeOutline, imageOutline, settingsOutline } from 'ionicons/icons';
import { storeToRefs } from 'pinia';
import { computed, reactive, ref, watch } from 'vue';
import { useRouter } from 'vue-router';
import BaseAlbumList from '@/components/BaseAlbumList.vue';
import BaseHeader from '@/components/base/BaseHeader.vue';
import BaseModule from '@/components/base/BaseModule.vue';
import { uploadProfileImage } from '@/services/profileMedia';
import { searchAlbums } from '@/services/spotify';
import { useAuthStore } from '@/stores/auth';
import type { FavoriteAlbumEntry, PublicProfile } from '@/types/account';

const FAVORITE_ALBUM_SLOTS = 5;

const authStore = useAuthStore();
const router = useRouter();
const { publicProfile, user } = storeToRefs(authStore);

const isLoading = ref(true);
const isSaving = ref(false);
const isUploadingAvatar = ref(false);
const isUploadingBanner = ref(false);
const saveError = ref('');
const saveSuccess = ref('');
const avatarFileInput = ref<HTMLInputElement | null>(null);
const bannerFileInput = ref<HTMLInputElement | null>(null);

const albumResults = ref<any[]>([]);
const albumQuery = ref('');
const albumSearchError = ref<string | null>(null);
const isSearchingAlbums = ref(false);
const hasSearchedAlbums = ref(false);
let albumSearchTimeout: number | undefined;
let latestAlbumSearchToken = 0;

const form = reactive({
  displayName: '',
  handle: '',
  statusText: '',
  bio: '',
  avatarUrl: '',
  bannerUrl: '',
  favoriteAlbums: [] as FavoriteAlbumEntry[],
});

const sanitizeFavoriteAlbums = (albums: FavoriteAlbumEntry[]) => albums
  .map(album => ({
    album_name: album.album_name.trim(),
    artist_name: album.artist_name.trim(),
    album_art_url: album.album_art_url?.trim() || null,
  }))
  .filter(album => album.album_name && album.artist_name)
  .slice(0, FAVORITE_ALBUM_SLOTS);

const previewProfile = computed((): PublicProfile => ({
  user_id: publicProfile.value?.user_id || user.value?.id || '',
  handle: form.handle.trim() || publicProfile.value?.handle || 'listener',
  display_name: form.displayName.trim() || publicProfile.value?.display_name || 'SoundSeed Explorer',
  avatar_url: form.avatarUrl.trim() || null,
  banner_url: form.bannerUrl.trim() || null,
  status_text: form.statusText.trim() || null,
  bio: form.bio.trim() || null,
  favorite_albums: sanitizeFavoriteAlbums(form.favoriteAlbums),
  provider_connections: publicProfile.value?.provider_connections || [],
  show_provider_connections: publicProfile.value?.show_provider_connections ?? true,
  joined_at: publicProfile.value?.joined_at || null,
  created_at: publicProfile.value?.created_at,
  updated_at: publicProfile.value?.updated_at,
}));

const previewFavoriteAlbums = computed(() => previewProfile.value.favorite_albums.map((album, index) => ({
  key: `${album.album_name}-${album.artist_name}-${index}`,
  title: album.album_name,
  artUrl: album.album_art_url,
})));

const initials = computed(() => {
  const source = previewProfile.value.display_name || 'SoundSeed';

  return source
    .split(' ')
    .filter(Boolean)
    .slice(0, 2)
    .map(part => part[0]?.toUpperCase())
    .join('') || 'SS';
});

const publicLinkPreview = computed(() => {
  if (typeof window === 'undefined') {
    return `/u/${previewProfile.value.handle}`;
  }

  return `${window.location.origin}/u/${previewProfile.value.handle}`;
});

const favoriteAlbumCount = computed(() => sanitizeFavoriteAlbums(form.favoriteAlbums).length);
const showAlbumResultsPanel = computed(() => {
  const hasQuery = albumQuery.value.trim().length > 1;
  return hasQuery || isSearchingAlbums.value || albumResults.value.length > 0 || hasSearchedAlbums.value || Boolean(albumSearchError.value);
});

const showToast = async (message: string, color: 'success' | 'warning' | 'danger' = 'success') => {
  const toast = await toastController.create({
    message,
    duration: 2400,
    color,
    position: 'top',
  });

  await toast.present();
};

const populateForm = (nextProfile: PublicProfile | null) => {
  form.displayName = nextProfile?.display_name || '';
  form.handle = nextProfile?.handle || '';
  form.statusText = nextProfile?.status_text || '';
  form.bio = nextProfile?.bio || '';
  form.avatarUrl = nextProfile?.avatar_url || '';
  form.bannerUrl = nextProfile?.banner_url || '';
  form.favoriteAlbums = sanitizeFavoriteAlbums(nextProfile?.favorite_albums || []);
};

const loadProfile = async () => {
  isLoading.value = true;
  saveError.value = '';
  saveSuccess.value = '';

  try {
    await authStore.refreshPublicProfile();
    populateForm(publicProfile.value);
  } catch (error: any) {
    saveError.value = error?.message || 'Unable to load your public profile.';
  } finally {
    isLoading.value = false;
  }
};

const triggerMediaPicker = (kind: 'avatar' | 'banner') => {
  if (kind === 'avatar') {
    avatarFileInput.value?.click();
    return;
  }

  bannerFileInput.value?.click();
};

const handleMediaInput = async (event: Event, kind: 'avatar' | 'banner') => {
  const target = event.target as HTMLInputElement | null;
  const file = target?.files?.[0];
  if (!file || !user.value?.id) {
    if (target) target.value = '';
    return;
  }

  if (kind === 'avatar') {
    isUploadingAvatar.value = true;
  } else {
    isUploadingBanner.value = true;
  }

  try {
    const uploadedUrl = await uploadProfileImage({
      userId: user.value.id,
      file,
      kind,
    });

    if (kind === 'avatar') {
      form.avatarUrl = uploadedUrl;
    } else {
      form.bannerUrl = uploadedUrl;
    }

    await showToast(`${kind === 'avatar' ? 'Avatar' : 'Banner'} uploaded successfully.`, 'success');
  } catch (error: any) {
    await showToast(error?.message || `Unable to upload the ${kind} image right now.`, 'danger');
  } finally {
    if (kind === 'avatar') {
      isUploadingAvatar.value = false;
    } else {
      isUploadingBanner.value = false;
    }

    if (target) {
      target.value = '';
    }
  }
};

const runAlbumSearch = async (query: string, token: number) => {
  try {
    const results = await searchAlbums(query);
    if (token !== latestAlbumSearchToken) return;

    albumResults.value = results;
    hasSearchedAlbums.value = true;
    albumSearchError.value = null;
  } catch (error: any) {
    if (token !== latestAlbumSearchToken) return;

    albumResults.value = [];
    hasSearchedAlbums.value = true;
    albumSearchError.value = 'Unable to search right now. Try again in a moment.';

    if (error?.message === 'SPOTIFY_AUTH_EXPIRED' || error?.message === 'SPOTIFY_LINK_REQUIRED') {
      await showToast(
        error.message === 'SPOTIFY_LINK_REQUIRED'
          ? 'Album search is temporarily unavailable for accounts without Spotify while the provider migration is underway.'
          : 'Spotify access needs attention. Album search is temporarily unavailable until it is reconnected.',
        'warning'
      );
    }
  } finally {
    if (token === latestAlbumSearchToken) {
      isSearchingAlbums.value = false;
    }
  }
};

const handleAlbumSearchInput = (event: CustomEvent) => {
  const query = (event.detail.value || '').trimStart();
  albumQuery.value = query;

  if (albumSearchTimeout) {
    window.clearTimeout(albumSearchTimeout);
  }

  if (query.length <= 1) {
    latestAlbumSearchToken += 1;
    isSearchingAlbums.value = false;
    hasSearchedAlbums.value = false;
    albumSearchError.value = null;
    albumResults.value = [];
    return;
  }

  const currentToken = latestAlbumSearchToken + 1;
  latestAlbumSearchToken = currentToken;
  isSearchingAlbums.value = true;
  albumSearchError.value = null;

  albumSearchTimeout = window.setTimeout(() => {
    runAlbumSearch(query, currentToken);
  }, 320);
};

const clearAlbumSearch = () => {
  if (albumSearchTimeout) {
    window.clearTimeout(albumSearchTimeout);
  }

  albumQuery.value = '';
  isSearchingAlbums.value = false;
  hasSearchedAlbums.value = false;
  albumSearchError.value = null;
  albumResults.value = [];
};

const handleSelectAlbum = async (album: any) => {
  if (favoriteAlbumCount.value >= FAVORITE_ALBUM_SLOTS) {
    await showToast('You can only feature up to five albums.', 'warning');
    return;
  }

  const artistName = album.artists?.map((artist: any) => artist.name).join(', ') || 'Unknown artist';
  const duplicate = form.favoriteAlbums.some(entry => entry.album_name === album.name && entry.artist_name === artistName);
  if (duplicate) {
    await showToast('That album is already featured.', 'warning');
    return;
  }

  form.favoriteAlbums.push({
    album_name: album.name,
    artist_name: artistName,
    album_art_url: album.images?.[0]?.url || null,
  });

  clearAlbumSearch();
};

const removeFavoriteAlbum = (index: number) => {
  form.favoriteAlbums.splice(index, 1);
};

const saveProfile = async () => {
  saveError.value = '';
  saveSuccess.value = '';
  isSaving.value = true;

  try {
    await authStore.updatePublicProfile({
      handle: form.handle,
      display_name: form.displayName,
      status_text: form.statusText,
      bio: form.bio,
      avatar_url: form.avatarUrl || null,
      banner_url: form.bannerUrl || null,
      favorite_albums: sanitizeFavoriteAlbums(form.favoriteAlbums),
    });

    populateForm(publicProfile.value);
    saveSuccess.value = 'Public profile updated.';
  } catch (error: any) {
    saveError.value = error?.message || 'Unable to save your public profile.';
  } finally {
    isSaving.value = false;
  }
};

watch(() => publicProfile.value, nextValue => {
  if (!isSaving.value) {
    populateForm(nextValue);
  }
});

loadProfile();
</script>