<template>
  <ion-page>
    <ion-content :fullscreen="true">
      <AuthStageShell
        eyebrow="Welcome back"
        title="Log in to SoundSeed"
        subtitle="Use the method you originally chose. If your setup was never finished, you will land on the first incomplete screen."
        back-to="/auth"
      >
        <form class="auth-form" @submit.prevent="handleLogin">
          <label class="auth-field">
            <span class="auth-label">Email</span>
            <input v-model="form.email" class="auth-input" type="email" autocomplete="email" placeholder="name@example.com" />
          </label>

          <label class="auth-field">
            <span class="auth-label">Password</span>
            <input v-model="form.password" class="auth-input" type="password" autocomplete="current-password" placeholder="Your password" />
          </label>

          <button class="auth-primary" type="submit" :disabled="isSubmitting">
            {{ isSubmitting ? 'Logging in...' : 'Log in' }}
          </button>
        </form>

        <div class="auth-divider">
          <span></span>
          <p>or</p>
          <span></span>
        </div>

        <button type="button" class="auth-secondary" :disabled="isSubmitting" @click="handleSpotifyLogin">
          Continue with Spotify
        </button>

        <p v-if="error" class="auth-error">{{ error }}</p>

        <template #footer>
          <button type="button" class="auth-link" @click="goToSignup">
            Need an account? Sign up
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
});

const error = ref('');
const isSubmitting = ref(false);
const redirectQuery = computed(() => typeof route.query.redirect === 'string'
  ? { redirect: route.query.redirect }
  : undefined);

const resolveAuthenticatedPath = () => authStore.nextOnboardingPath || (typeof route.query.redirect === 'string'
  ? route.query.redirect
  : '/tabs/tab1');

const buildReturnPath = (path: string) => {
  const params = new URLSearchParams();

  if (typeof route.query.redirect === 'string') {
    params.set('redirect', route.query.redirect);
  }

  return `${path}${params.toString() ? `?${params.toString()}` : ''}`;
};

const handleLogin = async () => {
  error.value = '';

  if (!form.email.trim() || !form.password.trim()) {
    error.value = 'Email and password are required.';
    return;
  }

  isSubmitting.value = true;

  try {
    await authStore.signInWithEmail({
      email: form.email.trim(),
      password: form.password,
    });

    await router.replace(resolveAuthenticatedPath());
  } catch (err: any) {
    error.value = err?.message || 'Unable to log in right now.';
  } finally {
    isSubmitting.value = false;
  }
};

const handleSpotifyLogin = async () => {
  error.value = '';
  isSubmitting.value = true;

  try {
    await authStore.signInWithSpotify(buildReturnPath('/auth/login'));
  } catch (err: any) {
    error.value = err?.message || 'Unable to start Spotify login.';
    isSubmitting.value = false;
  }
};

const goToSignup = () => {
  router.push({ path: '/auth/signup', query: redirectQuery.value });
};
</script>