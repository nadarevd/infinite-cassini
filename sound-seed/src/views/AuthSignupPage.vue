<template>
  <ion-page>
    <ion-content :fullscreen="true">
      <AuthStageShell
        eyebrow="Step 1 of 4"
        title="Choose how to start"
        subtitle="Pick Spotify for the fastest path, or create the account with email and authorize Spotify in the very next screen."
        :current-step="1"
        :total-steps="4"
        back-to="/auth"
      >
        <div class="auth-option-grid">
          <button type="button" class="auth-option-card" :disabled="isSubmitting" @click="handleSpotifySignup">
            <div class="auth-option-top">
              <div class="auth-option-icon">
                <ion-icon :icon="musicalNotesOutline" />
              </div>
              <ion-icon :icon="arrowForward" />
            </div>
            <p class="auth-option-title">Sign up with Spotify</p>
            <p class="auth-option-copy">Fastest route. We can prefill the account from Spotify and skip the separate authorization screen.</p>
          </button>

          <button type="button" class="auth-option-card" @click="goToEmailSignup">
            <div class="auth-option-top">
              <div class="auth-option-icon">
                <ion-icon :icon="mailOutline" />
              </div>
              <ion-icon :icon="arrowForward" />
            </div>
            <p class="auth-option-title">Create with email</p>
            <p class="auth-option-copy">Create the account first, then move directly into Spotify authorization before profile setup.</p>
          </button>
        </div>

        <p class="auth-muted">This screen is intentionally only about the signup method. Profile details come later in their own step.</p>
        <p v-if="error" class="auth-error">{{ error }}</p>

        <template #footer>
          <button type="button" class="auth-link" @click="goToLogin">
            Already have an account? Log in
          </button>
        </template>
      </AuthStageShell>
    </ion-content>
  </ion-page>
</template>

<script setup lang="ts">
import { IonContent, IonIcon, IonPage } from '@ionic/vue';
import { arrowForward, mailOutline, musicalNotesOutline } from 'ionicons/icons';
import { computed, ref } from 'vue';
import { useRoute, useRouter } from 'vue-router';
import AuthStageShell from '@/components/auth/AuthStageShell.vue';
import { useAuthStore } from '@/stores/auth';

const authStore = useAuthStore();
const route = useRoute();
const router = useRouter();

const error = ref('');
const isSubmitting = ref(false);
const redirectQuery = computed(() => typeof route.query.redirect === 'string'
  ? { redirect: route.query.redirect }
  : undefined);

const buildReturnPath = (path: string) => {
  const params = new URLSearchParams();

  if (typeof route.query.redirect === 'string') {
    params.set('redirect', route.query.redirect);
  }

  return `${path}${params.toString() ? `?${params.toString()}` : ''}`;
};

const handleSpotifySignup = async () => {
  error.value = '';
  isSubmitting.value = true;

  try {
    await authStore.signInWithSpotify(buildReturnPath('/auth/signup'));
  } catch (err: any) {
    error.value = err?.message || 'Unable to start Spotify signup.';
    isSubmitting.value = false;
  }
};

const goToEmailSignup = () => {
  router.push({ path: '/auth/signup/email', query: redirectQuery.value });
};

const goToLogin = () => {
  router.push({ path: '/auth/login', query: redirectQuery.value });
};
</script>