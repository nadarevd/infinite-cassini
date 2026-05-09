<template>
  <ion-page>
    <ion-content :fullscreen="true">
      <AuthStageShell
        eyebrow="Ready to plant"
        title="You're all set"
        subtitle="Once you continue, this setup is marked complete and should not show again for this account. Music services can be connected later."
        :current-step="3"
        :total-steps="3"
      >
        <div class="complete-visual">Completion artwork placeholder</div>

        <div class="auth-card complete-summary">
          <div>
            <p class="summary-label">Profile</p>
            <p class="summary-value">{{ displayName }}</p>
          </div>
          <div>
            <p class="summary-label">Music Access</p>
            <p class="summary-value">{{ hasSpotifyApiAccess ? 'Spotify connected' : hasSpotifyLinked ? 'Spotify needs reconnection' : 'Optional for now' }}</p>
          </div>
          <div>
            <p class="summary-label">Taste</p>
            <p class="summary-value">{{ tasteSummary }}</p>
          </div>
        </div>

        <div class="auth-inline-actions">
          <button type="button" class="auth-secondary" :disabled="isSaving" @click="finishSetup('/tabs/profile')">
            Check your profile
          </button>
          <button type="button" class="auth-primary" :disabled="isSaving" @click="finishSetup('/tabs/tab1')">
            {{ isSaving ? 'Finishing...' : 'Start planting' }}
          </button>
        </div>

        <p v-if="error" class="auth-error">{{ error }}</p>
      </AuthStageShell>
    </ion-content>
  </ion-page>
</template>

<script setup lang="ts">
import { IonContent, IonPage } from '@ionic/vue';
import { computed, ref } from 'vue';
import { storeToRefs } from 'pinia';
import { useRouter } from 'vue-router';
import AuthStageShell from '@/components/auth/AuthStageShell.vue';
import { useAuthStore } from '@/stores/auth';

const authStore = useAuthStore();
const router = useRouter();
const { displayName, hasSpotifyLinked, hasSpotifyApiAccess, profile } = storeToRefs(authStore);

const isSaving = ref(false);
const error = ref('');

const tasteSummary = computed(() => {
  const taste = profile.value?.taste_profile;

  if (!taste) {
    return 'Taste profile saved';
  }

  const parts = [
    taste.favorite_genres.join(', '),
    taste.discovery_modes.join(', '),
    taste.favorite_artists.join(', '),
  ].filter(Boolean);

  return parts.join(' • ') || 'Taste profile saved';
});

const finishSetup = async (destination: string) => {
  error.value = '';
  isSaving.value = true;

  try {
    if (!profile.value?.onboarding_completed) {
      await authStore.completeOnboarding();
    }

    router.replace(destination);
  } catch (err: any) {
    error.value = err?.message || 'Unable to finalize setup.';
    isSaving.value = false;
  }
};
</script>

<style scoped>
.complete-visual {
  min-height: 220px;
  border-radius: 28px;
  border: 1px dashed rgba(255, 255, 255, 0.12);
  background: linear-gradient(180deg, rgba(255, 255, 255, 0.06), rgba(255, 255, 255, 0.02));
  color: var(--ss-text-3);
  display: flex;
  align-items: flex-end;
  padding: 18px;
  font-size: 0.76rem;
  letter-spacing: 0.14em;
  text-transform: uppercase;
}

.complete-summary {
  display: grid;
  gap: 16px;
}

.summary-label,
.summary-value {
  margin: 0;
}

.summary-label {
  color: var(--ss-text-3);
  font-size: 0.74rem;
  letter-spacing: 0.14em;
  text-transform: uppercase;
}

.summary-value {
  color: white;
  font-size: 0.98rem;
  line-height: 1.6;
}
</style>