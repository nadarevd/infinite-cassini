<template>
  <ion-page>
    <ion-content :fullscreen="true">
      <AuthStageShell
        eyebrow="Optional connection"
        title="Connect Spotify"
        subtitle="Spotify is no longer required for account setup, but it can still power track search, previews, and playlist actions while the provider migration is underway."
      >
        <div class="auth-card">
          <p class="auth-option-title">What this unlocks</p>
          <div class="permission-list">
            <div class="permission-row">
              <ion-icon :icon="searchOutline" />
              <div>
                <p class="permission-title">Track search</p>
                <p class="auth-option-copy">Search Spotify tracks while dropping or inspecting seeds.</p>
              </div>
            </div>
            <div class="permission-row">
              <ion-icon :icon="libraryOutline" />
              <div>
                <p class="permission-title">Library-aware actions</p>
                <p class="auth-option-copy">Keep future discovery and recommendation features connected to the same account.</p>
              </div>
            </div>
            <div class="permission-row">
              <ion-icon :icon="lockClosedOutline" />
              <div>
                <p class="permission-title">Safe reauthorization</p>
                <p class="auth-option-copy">Spotify can be re-linked later without signing the user out of SoundSeed.</p>
              </div>
            </div>
          </div>
        </div>

        <div class="auth-card">
          <p class="auth-option-title">Status</p>
          <p class="auth-option-copy">
            {{ spotifyStatusCopy }}
          </p>
        </div>

        <button type="button" class="auth-primary" :disabled="isSubmitting" @click="handleSpotifyStep">
          {{ spotifyActionLabel }}
        </button>

        <p v-if="error" class="auth-error">{{ error }}</p>
      </AuthStageShell>
    </ion-content>
  </ion-page>
</template>

<script setup lang="ts">
import { IonContent, IonIcon, IonPage } from '@ionic/vue';
import { libraryOutline, lockClosedOutline, searchOutline } from 'ionicons/icons';
import { computed, onMounted, ref } from 'vue';
import { useRoute, useRouter } from 'vue-router';
import { storeToRefs } from 'pinia';
import AuthStageShell from '@/components/auth/AuthStageShell.vue';
import { useAuthStore } from '@/stores/auth';

const authStore = useAuthStore();
const router = useRouter();
const route = useRoute();
const { hasSpotifyLinked, hasSpotifyApiAccess, needsSpotifyReconnect } = storeToRefs(authStore);

const isSubmitting = ref(false);
const error = ref('');
const isIdentityConflict = ref(false);

onMounted(() => {
  const errorCode = route.query.error_code as string | undefined;

  if (errorCode === 'identity_already_exists') {
    isIdentityConflict.value = true;
    error.value = 'This Spotify account is already linked to a different SoundSeed account. Use a different Spotify account, or sign in to the original SoundSeed account and manage the connection there.';
    // Clean the error params from the URL without triggering a navigation
    router.replace({ path: route.path, query: {} });
  }
});

const spotifyStatusCopy = computed(() => {
  if (hasSpotifyApiAccess.value) {
    return 'Spotify is connected and ready for search, planting, and playlist actions.';
  }

  if (needsSpotifyReconnect.value) {
    return 'Spotify is linked, but SoundSeed needs a fresh authorization before it can search or update playlists again.';
  }

  return 'Spotify is not linked. Connect it only if you want Spotify-powered search, previews, or playlist actions.';
});

const spotifyActionLabel = computed(() => {
  if (isSubmitting.value) return 'Redirecting...';
  if (isIdentityConflict.value) return 'Sign out and switch account';
  if (hasSpotifyApiAccess.value) return 'Continue to profile';
  if (hasSpotifyLinked.value) return 'Reconnect Spotify';
  return 'Authorize Spotify';
});

const handleSpotifyStep = async () => {
  error.value = '';

  if (isIdentityConflict.value) {
    await authStore.signOut();
    router.replace('/auth/login');
    return;
  }

  if (hasSpotifyApiAccess.value) {
    router.replace('/setup/profile');
    return;
  }

  isSubmitting.value = true;

  try {
    if (hasSpotifyLinked.value) {
      await authStore.reauthorizeSpotify('/setup/spotify');
    } else {
      await authStore.linkSpotify('/setup/spotify');
    }
  } catch (err: any) {
    error.value = err?.message || 'Unable to start Spotify authorization.';
    isSubmitting.value = false;
  }
};
</script>

<style scoped>
.permission-list {
  display: grid;
  gap: 16px;
  margin-top: 18px;
}

.permission-row {
  display: grid;
  grid-template-columns: 20px 1fr;
  gap: 12px;
  align-items: start;
  color: white;
}

.permission-title {
  margin: 0 0 4px;
  color: white;
  font-weight: 700;
}
</style>