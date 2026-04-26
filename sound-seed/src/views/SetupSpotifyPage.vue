<template>
  <ion-page>
    <ion-content :fullscreen="true">
      <AuthStageShell
        eyebrow="Step 2 of 4"
        title="Authorize Spotify"
        subtitle="Track search, nearby seeds, and planting actions all depend on Spotify access, so this is its own dedicated step."
        :current-step="2"
        :total-steps="4"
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
            {{ hasSpotifyLinked ? 'Spotify is already connected for this account.' : 'Spotify is not linked yet. Authorize it now to continue.' }}
          </p>
        </div>

        <button type="button" class="auth-primary" :disabled="isSubmitting" @click="handleSpotifyStep">
          {{ isSubmitting ? 'Redirecting...' : hasSpotifyLinked ? 'Continue to profile' : 'Authorize Spotify' }}
        </button>

        <p v-if="error" class="auth-error">{{ error }}</p>
      </AuthStageShell>
    </ion-content>
  </ion-page>
</template>

<script setup lang="ts">
import { IonContent, IonIcon, IonPage } from '@ionic/vue';
import { libraryOutline, lockClosedOutline, searchOutline } from 'ionicons/icons';
import { ref } from 'vue';
import { useRouter } from 'vue-router';
import { storeToRefs } from 'pinia';
import AuthStageShell from '@/components/auth/AuthStageShell.vue';
import { useAuthStore } from '@/stores/auth';

const authStore = useAuthStore();
const router = useRouter();
const { hasSpotifyLinked } = storeToRefs(authStore);

const isSubmitting = ref(false);
const error = ref('');

const handleSpotifyStep = async () => {
  error.value = '';

  if (hasSpotifyLinked.value) {
    router.replace('/setup/profile');
    return;
  }

  isSubmitting.value = true;

  try {
    await authStore.linkSpotify('/setup/spotify');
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