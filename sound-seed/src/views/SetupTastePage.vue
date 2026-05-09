<template>
  <ion-page>
    <ion-content :fullscreen="true">
      <AuthStageShell
        eyebrow="Step 3 of 3"
        title="Tell us about your taste"
        subtitle="Keep the questions small. We only need enough to personalize the account before setup is complete."
        :current-step="3"
        :total-steps="3"
      >
        <div class="auth-stack">
          <div class="auth-card">
            <p class="auth-option-title">Favorite genres</p>
            <div class="auth-chip-grid taste-chip-grid">
              <button
                v-for="genre in genreOptions"
                :key="genre"
                type="button"
                class="auth-chip"
                :class="{ selected: form.favoriteGenres.includes(genre) }"
                @click="toggleChoice(form.favoriteGenres, genre)"
              >
                {{ genre }}
              </button>
            </div>
          </div>

          <div class="auth-card">
            <p class="auth-option-title">What do you usually hunt for?</p>
            <div class="auth-chip-grid taste-chip-grid">
              <button
                v-for="mode in discoveryOptions"
                :key="mode"
                type="button"
                class="auth-chip"
                :class="{ selected: form.discoveryModes.includes(mode) }"
                @click="toggleChoice(form.discoveryModes, mode)"
              >
                {{ mode }}
              </button>
            </div>
          </div>

          <label class="auth-field">
            <span class="auth-label">Favorite artists</span>
            <input v-model="form.favoriteArtistsText" class="auth-input" type="text" placeholder="Separate artists with commas" />
          </label>

          <label class="auth-field">
            <span class="auth-label">Anything else?</span>
            <textarea v-model="form.notes" class="auth-textarea" rows="4" placeholder="Optional note about your listening taste"></textarea>
          </label>

          <button class="auth-primary" type="button" :disabled="isSaving" @click="saveTaste">
            {{ isSaving ? 'Saving taste...' : 'Review setup' }}
          </button>
        </div>

        <p v-if="error" class="auth-error">{{ error }}</p>
      </AuthStageShell>
    </ion-content>
  </ion-page>
</template>

<script setup lang="ts">
import { IonContent, IonPage } from '@ionic/vue';
import { reactive, ref } from 'vue';
import { storeToRefs } from 'pinia';
import { useRouter } from 'vue-router';
import AuthStageShell from '@/components/auth/AuthStageShell.vue';
import { useAuthStore } from '@/stores/auth';
import type { TasteProfileInput } from '@/types/account';

const genreOptions = ['Hip-Hop', 'Afrobeats', 'House', 'Indie', 'R&B', 'Pop', 'Jazz', 'Ambient'];
const discoveryOptions = ['Hidden gems', 'Local artists', 'Club energy', 'Late-night', 'Lyrics first', 'Instrumental texture'];

const authStore = useAuthStore();
const router = useRouter();
const { profile } = storeToRefs(authStore);

const form = reactive({
  favoriteGenres: profile.value?.taste_profile?.favorite_genres ? [...profile.value.taste_profile.favorite_genres] : [] as string[],
  discoveryModes: profile.value?.taste_profile?.discovery_modes ? [...profile.value.taste_profile.discovery_modes] : [] as string[],
  favoriteArtistsText: profile.value?.taste_profile?.favorite_artists?.join(', ') || '',
  notes: profile.value?.taste_profile?.notes || '',
});

const isSaving = ref(false);
const error = ref('');

const toggleChoice = (collection: string[], value: string) => {
  const index = collection.indexOf(value);

  if (index >= 0) {
    collection.splice(index, 1);
    return;
  }

  collection.push(value);
};

const saveTaste = async () => {
  error.value = '';

  if (form.favoriteGenres.length === 0) {
    error.value = 'Pick at least one genre.';
    return;
  }

  if (form.discoveryModes.length === 0) {
    error.value = 'Choose at least one discovery mode.';
    return;
  }

  const payload: TasteProfileInput = {
    favorite_genres: [...form.favoriteGenres],
    favorite_artists: form.favoriteArtistsText
      .split(',')
      .map(value => value.trim())
      .filter(Boolean),
    discovery_modes: [...form.discoveryModes],
    energy_level: null,
    favorite_decade: null,
    notes: form.notes.trim() || null,
  };

  isSaving.value = true;

  try {
    await authStore.saveTasteProfile(payload);
    router.replace('/setup/complete');
  } catch (err: any) {
    error.value = err?.message || 'Unable to save taste details.';
  } finally {
    isSaving.value = false;
  }
};
</script>

<style scoped>
.taste-chip-grid {
  margin-top: 16px;
}
</style>