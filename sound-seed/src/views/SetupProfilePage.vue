<template>
  <ion-page>
    <ion-content :fullscreen="true">
      <AuthStageShell
        eyebrow="Step 2 of 3"
        title="Add your account details"
        subtitle="These private details stay on your account. Your display name and avatar will also seed the public profile you can customize later."
        :current-step="2"
        :total-steps="3"
      >
        <form class="auth-form" @submit.prevent="saveProfile">
          <div class="profile-grid">
            <label class="auth-field profile-grid-span-2">
              <span class="auth-label">Public display name</span>
              <input v-model="form.displayName" class="auth-input" type="text" autocomplete="nickname" placeholder="How SoundSeed should show you" />
            </label>

            <label class="auth-field">
              <span class="auth-label">First name</span>
              <input v-model="form.firstName" class="auth-input" type="text" autocomplete="given-name" placeholder="First name" />
            </label>

            <label class="auth-field">
              <span class="auth-label">Last name</span>
              <input v-model="form.lastName" class="auth-input" type="text" autocomplete="family-name" placeholder="Last name" />
            </label>

            <label class="auth-field">
              <span class="auth-label">Birthday</span>
              <input v-model="form.birthdate" class="auth-input" type="date" />
            </label>

            <label class="auth-field">
              <span class="auth-label">Public avatar URL</span>
              <input v-model="form.avatarUrl" class="auth-input" type="url" placeholder="Optional image URL" />
            </label>
          </div>

          <button class="auth-primary" type="submit" :disabled="isSaving">
            {{ isSaving ? 'Saving profile...' : 'Continue to taste' }}
          </button>
        </form>

        <p class="auth-muted">If account data was available from your sign-in provider, it should be prefilled here. You can fine-tune the public-facing profile after setup from the Profile tab.</p>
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
import type { AccountProfileInput } from '@/types/account';

const authStore = useAuthStore();
const router = useRouter();
const { profile, displayName, avatarUrl } = storeToRefs(authStore);

const form = reactive({
  displayName: profile.value?.display_name || displayName.value || '',
  firstName: profile.value?.first_name || '',
  lastName: profile.value?.last_name || '',
  birthdate: profile.value?.birthdate || '',
  avatarUrl: profile.value?.avatar_url || avatarUrl.value || '',
});

const isSaving = ref(false);
const error = ref('');

const saveProfile = async () => {
  error.value = '';

  if (!form.displayName.trim()) {
    error.value = 'Display name is required.';
    return;
  }

  if (!form.firstName.trim() || !form.lastName.trim()) {
    error.value = 'First and last name are required.';
    return;
  }

  if (!form.birthdate) {
    error.value = 'Birthday is required.';
    return;
  }

  const payload: AccountProfileInput = {
    display_name: form.displayName.trim(),
    first_name: form.firstName.trim(),
    last_name: form.lastName.trim(),
    birthdate: form.birthdate,
    avatar_url: form.avatarUrl.trim() || null,
  };

  isSaving.value = true;

  try {
    await authStore.updateAccountProfile(payload);
    router.replace('/setup/taste');
  } catch (err: any) {
    error.value = err?.message || 'Unable to save profile details.';
  } finally {
    isSaving.value = false;
  }
};
</script>

<style scoped>
.profile-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 14px;
}

.profile-grid-span-2 {
  grid-column: span 2;
}

@media (max-width: 640px) {
  .profile-grid {
    grid-template-columns: 1fr;
  }

  .profile-grid-span-2 {
    grid-column: span 1;
  }
}
</style>