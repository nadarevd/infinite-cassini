<template>
  <ion-page>
    <ion-content :fullscreen="true">
      <AuthStageShell
        eyebrow="Step 1 of 4"
        title="Sign up"
        subtitle="Email first, with Spotify and Google right below."
        :current-step="1"
        :total-steps="4"
        back-to="/auth"
        centered
      >
        <div class="rounded-[32px] bg-[#0d0d0e] px-5 py-6 shadow-[0_30px_80px_rgba(0,0,0,0.48)] ring-1 ring-white/5">
          <form class="space-y-3" @submit.prevent="handleEmailSignup">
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
                autocomplete="new-password"
                placeholder="Password"
              />
            </div>

            <button
              class="h-14 w-full rounded-full bg-ss-green text-[15px] font-semibold text-black transition active:scale-[0.985] disabled:opacity-60"
              type="submit"
              :disabled="isSubmitting"
            >
              {{ isSubmitting ? 'Creating account...' : 'Continue with Email' }}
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
              @click="handleSpotifySignup"
            >
              <ion-icon :icon="musicalNotesOutline" class="text-base text-ss-green" />
              <span>Continue with Spotify</span>
            </button>

            <button
              type="button"
              class="flex h-14 w-full items-center justify-center gap-3 rounded-full bg-[#171717] px-5 text-[15px] font-medium text-white shadow-[inset_0_1px_0_rgba(255,255,255,0.03)] transition active:scale-[0.985]"
              @click="handleGoogleSignup"
            >
              <ion-icon :icon="logoGoogle" class="text-base text-white" />
              <span>Continue with Google</span>
            </button>
          </div>
        </div>

        <p class="text-center text-[13px] leading-6 text-ss-text2">Email and Spotify are live today. Google stays visible now so the auth stack will not shift later.</p>
        <p v-if="notice" class="rounded-[24px] bg-white/5 px-4 py-3 text-sm leading-6 text-[#d4d4d8]">{{ notice }}</p>
        <p v-if="error" class="rounded-[24px] bg-red-500/10 px-4 py-3 text-sm leading-6 text-red-300">{{ error }}</p>

        <template #footer>
          <button type="button" class="w-full text-center text-[14px] font-medium text-white/90" @click="goToLogin">
            Already have an account? <span class="font-semibold text-white">Log in</span>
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

const buildReturnPath = (path: string) => {
  const params = new URLSearchParams();

  if (typeof route.query.redirect === 'string') {
    params.set('redirect', route.query.redirect);
  }

  return `${path}${params.toString() ? `?${params.toString()}` : ''}`;
};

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

  isSubmitting.value = true;

  try {
    const result = await authStore.signUpWithEmail({
      email: form.email.trim(),
      password: form.password,
    });

    if (result.requiresEmailConfirmation) {
      notice.value = 'Check your inbox to confirm your email, then log in to continue setup.';
    } else {
      await router.replace(resolveAuthenticatedPath());
    }
  } catch (err: any) {
    error.value = err?.message || 'Unable to create the account right now.';
  } finally {
    isSubmitting.value = false;
  }
};

const handleSpotifySignup = async () => {
  error.value = '';
  notice.value = '';
  isSubmitting.value = true;

  try {
    await authStore.signInWithSpotify(buildReturnPath('/auth/signup'));
  } catch (err: any) {
    error.value = err?.message || 'Unable to start Spotify signup.';
    isSubmitting.value = false;
  }
};

const handleGoogleSignup = () => {
  error.value = '';
  notice.value = 'Google signup is the next auth connection. Use email or Spotify for now.';
};

const goToLogin = () => {
  router.push({ path: '/auth/login', query: redirectQuery.value });
};
</script>
