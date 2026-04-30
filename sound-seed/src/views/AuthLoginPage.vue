<template>
  <ion-page>
    <ion-content :fullscreen="true">
      <AuthStageShell
        eyebrow="Welcome back"
        title="Log in"
        subtitle="Email first, with Spotify and Google right below."
        back-to="/auth"
        centered
      >
        <div class="rounded-[32px] bg-[#0d0d0e] px-5 py-6 shadow-[0_30px_80px_rgba(0,0,0,0.48)] ring-1 ring-white/5">
          <form class="space-y-3" @submit.prevent="handleLogin">
            <div class="flex h-14 items-center gap-3 rounded-full bg-[#171717] px-4 shadow-[inset_0_1px_0_rgba(255,255,255,0.03)]">
              <ion-icon :icon="mailOutline" class="shrink-0 text-[15px] text-ss-text3" />
              <input
                v-model="form.email"
                class="h-full flex-1 bg-transparent text-[15px] text-white outline-none placeholder:text-ss-text3"
                type="email"
                autocomplete="email"
                placeholder="Email"
              />
            </div>

            <div class="flex h-14 items-center gap-3 rounded-full bg-[#171717] px-4 shadow-[inset_0_1px_0_rgba(255,255,255,0.03)]">
              <ion-icon :icon="lockClosedOutline" class="shrink-0 text-[15px] text-ss-text3" />
              <input
                v-model="form.password"
                class="h-full flex-1 bg-transparent text-[15px] text-white outline-none placeholder:text-ss-text3"
                type="password"
                autocomplete="current-password"
                placeholder="Password"
              />
            </div>

            <button
              type="button"
              class="w-full text-center text-[13px] font-medium text-ss-text2 underline decoration-ss-text3/60 underline-offset-4"
              @click="handleForgotPassword"
            >
              Forgot Password?
            </button>

            <button
              class="h-14 w-full rounded-full bg-ss-green text-[15px] font-semibold text-black transition active:scale-[0.985] disabled:opacity-60"
              type="submit"
              :disabled="isSubmitting"
            >
              {{ isSubmitting ? 'Logging in...' : 'Log in' }}
            </button>
          </form>

          <div class="my-5 flex items-center gap-3 text-[11px] uppercase tracking-[0.22em] text-ss-text3">
            <span class="h-px flex-1 bg-white/8"></span>
            <span>or</span>
            <span class="h-px flex-1 bg-white/8"></span>
          </div>

          <div class="space-y-3">
            <button
              type="button"
              class="flex h-14 w-full items-center justify-center gap-3 rounded-full bg-[#171717] px-5 text-[15px] font-medium text-white shadow-[inset_0_1px_0_rgba(255,255,255,0.03)] transition active:scale-[0.985] disabled:opacity-60"
              :disabled="isSubmitting"
              @click="handleSpotifyLogin"
            >
              <ion-icon :icon="musicalNotesOutline" class="text-base text-ss-green" />
              <span>Continue with Spotify</span>
            </button>

            <button
              type="button"
              class="flex h-14 w-full items-center justify-center gap-3 rounded-full bg-[#171717] px-5 text-[15px] font-medium text-white shadow-[inset_0_1px_0_rgba(255,255,255,0.03)] transition active:scale-[0.985]"
              @click="handleGoogleLogin"
            >
              <ion-icon :icon="logoGoogle" class="text-base text-white" />
              <span>Continue with Google</span>
            </button>
          </div>
        </div>

        <p class="text-center text-[13px] leading-6 text-ss-text2">If your setup was never finished, login still drops you onto the first incomplete onboarding step.</p>
        <p v-if="notice" class="rounded-[24px] bg-white/5 px-4 py-3 text-sm leading-6 text-[#d4d4d8]">{{ notice }}</p>
        <p v-if="error" class="rounded-[24px] bg-red-500/10 px-4 py-3 text-sm leading-6 text-red-300">{{ error }}</p>

        <template #footer>
          <button type="button" class="w-full text-center text-[14px] font-medium text-white/90" @click="goToSignup">
            Need an account? <span class="font-semibold text-white">Sign up</span>
          </button>
        </template>
      </AuthStageShell>
    </ion-content>
  </ion-page>
</template>

<script setup lang="ts">
import { IonContent, IonIcon, IonPage } from '@ionic/vue';
import { lockClosedOutline, logoGoogle, mailOutline, musicalNotesOutline } from 'ionicons/icons';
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
const notice = ref('');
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
  notice.value = '';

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
  notice.value = '';
  isSubmitting.value = true;

  try {
    await authStore.signInWithSpotify(buildReturnPath('/auth/login'));
  } catch (err: any) {
    error.value = err?.message || 'Unable to start Spotify login.';
    isSubmitting.value = false;
  }
};

const handleGoogleLogin = () => {
  error.value = '';
  notice.value = 'Google login is next on the auth roadmap. Use email or Spotify for now.';
};

const handleForgotPassword = () => {
  error.value = '';
  notice.value = 'Password reset is not wired yet. Use your existing email or Spotify path for now.';
};

const goToSignup = () => {
  router.push({ path: '/auth/signup', query: redirectQuery.value });
};
</script>
