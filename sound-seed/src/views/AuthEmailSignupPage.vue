<template>
  <ion-page>
    <ion-content :fullscreen="true">
      <AuthStageShell
        eyebrow="Step 1 of 4"
        title="Create with email"
        subtitle="This screen only creates the SoundSeed account. Spotify authorization happens immediately after if the account is created successfully."
        :current-step="1"
        :total-steps="4"
        back-to="/auth/signup"
      >
        <form class="auth-form" @submit.prevent="handleEmailSignup">
          <label class="auth-field">
            <span class="auth-label">Email</span>
            <input v-model="form.email" class="auth-input" type="email" autocomplete="email" placeholder="name@example.com" />
          </label>

          <label class="auth-field">
            <span class="auth-label">Password</span>
            <input v-model="form.password" class="auth-input" type="password" autocomplete="new-password" placeholder="At least 8 characters" />
          </label>

          <label class="auth-field">
            <span class="auth-label">Confirm password</span>
            <input v-model="form.confirmPassword" class="auth-input" type="password" autocomplete="new-password" placeholder="Repeat your password" />
          </label>

          <button class="auth-primary" type="submit" :disabled="isSubmitting">
            {{ isSubmitting ? 'Creating account...' : 'Create account' }}
          </button>
        </form>

        <p v-if="notice" class="auth-notice">{{ notice }}</p>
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
import { IonContent, IonPage } from '@ionic/vue';
import { computed, reactive, ref } from 'vue';
import { useRoute, useRouter } from 'vue-router';
import AuthStageShell from '@/components/auth/AuthStageShell.vue';
import { useAuthStore } from '@/stores/auth';

const authStore = useAuthStore();
const route = useRoute();
const router = useRouter();

const form = reactive({
  email: '',
  password: '',
  confirmPassword: '',
});

const error = ref('');
const notice = ref('');
const isSubmitting = ref(false);
const redirectQuery = computed(() => typeof route.query.redirect === 'string'
  ? { redirect: route.query.redirect }
  : undefined);

const resolveAuthenticatedPath = () => authStore.nextOnboardingPath || '/setup/spotify';

const handleEmailSignup = async () => {
  error.value = '';
  notice.value = '';

  if (!form.email.trim() || !form.password.trim()) {
    error.value = 'Email and password are required.';
    return;
  }

  if (form.password.length < 8) {
    error.value = 'Use a password with at least 8 characters.';
    return;
  }

  if (form.password !== form.confirmPassword) {
    error.value = 'Passwords do not match.';
    return;
  }

  isSubmitting.value = true;

  try {
    const result = await authStore.signUpWithEmail({
      email: form.email.trim(),
      password: form.password,
    });

    if (result.requiresEmailConfirmation) {
      notice.value = 'Check your inbox to confirm your email, then log in to continue the rest of setup.';
    } else {
      await router.replace(resolveAuthenticatedPath());
    }
  } catch (err: any) {
    error.value = err?.message || 'Unable to create the account right now.';
  } finally {
    isSubmitting.value = false;
  }
};

const goToLogin = () => {
  router.push({ path: '/auth/login', query: redirectQuery.value });
};
</script>