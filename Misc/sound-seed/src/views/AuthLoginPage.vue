<template>
  <ion-page>
    <ion-content :fullscreen="true">
      <AuthStageShell
        eyebrow="Welcome back"
        title="Log in"
        back-to="/auth"
        centered
      >
        <BaseModule padding="p-0" surface-class="bg-meadow-canvas" border-class="border-meadow-lineStrong" :overflow-hidden="true">
          <div class="flex items-center justify-between border-b border-meadow-line px-4 py-2.5 font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">
            <span>{{ showResetForm ? 'Reset Password' : 'Credentials' }}</span>
            <span>Secure Entry</span>
          </div>

          <div class="px-4 py-4 sm:px-5 sm:py-5">
            <!-- Login form -->
            <form v-if="!showResetForm" class="space-y-3" @submit.prevent="handleLogin">
              <div class="flex h-11 items-center gap-3 border border-meadow-line bg-meadow-panel2 px-3">
                <ion-icon :icon="mailOutline" class="shrink-0 text-[14px] text-meadow-text3" />
                <input
                  v-model="form.email"
                  class="h-full flex-1 bg-transparent text-[14px] text-meadow-text outline-none placeholder:text-meadow-text3"
                  type="email"
                  autocomplete="email"
                  placeholder="Email"
                />
              </div>

              <div class="flex h-11 items-center gap-3 border border-meadow-line bg-meadow-panel2 px-3">
                <ion-icon :icon="lockClosedOutline" class="shrink-0 text-[14px] text-meadow-text3" />
                <input
                  v-model="form.password"
                  class="h-full flex-1 bg-transparent text-[14px] text-meadow-text outline-none placeholder:text-meadow-text3"
                  type="password"
                  autocomplete="current-password"
                  placeholder="Password"
                />
              </div>

              <button
                type="button"
                class="w-full text-center font-mono text-[11px] uppercase tracking-[0.14em] text-meadow-text3"
                @click="showResetForm = true"
              >
                Forgot password?
              </button>

              <BaseButton disposition="affirmative" size="md" type="submit" :disabled="isSubmitting">
                {{ isSubmitting ? 'Logging in...' : 'Log in' }}
              </BaseButton>
            </form>

            <!-- Forgot password form -->
            <form v-else class="space-y-3" @submit.prevent="handleSendReset">
              <p class="text-[13px] leading-5 text-meadow-text2">
                Enter your email address and we'll send you a link to reset your password.
              </p>

              <div class="flex h-11 items-center gap-3 border border-meadow-line bg-meadow-panel2 px-3">
                <ion-icon :icon="mailOutline" class="shrink-0 text-[14px] text-meadow-text3" />
                <input
                  v-model="resetEmail"
                  class="h-full flex-1 bg-transparent text-[14px] text-meadow-text outline-none placeholder:text-meadow-text3"
                  type="email"
                  autocomplete="email"
                  placeholder="Email"
                />
              </div>

              <BaseButton disposition="affirmative" size="md" type="submit" :disabled="isResetting">
                {{ isResetting ? 'Sending...' : 'Send reset link' }}
              </BaseButton>

              <button
                type="button"
                class="w-full text-center font-mono text-[11px] uppercase tracking-[0.14em] text-meadow-text3"
                @click="cancelReset"
              >
                Back to log in
              </button>
            </form>

            <template v-if="!showResetForm">
              <div class="my-4 flex items-center gap-3 font-mono text-[10px] uppercase tracking-[0.18em] text-meadow-text3">
                <span class="h-px flex-1 bg-meadow-line"></span>
                <span>or</span>
                <span class="h-px flex-1 bg-meadow-line"></span>
              </div>

              <BaseButton size="md" @click="handleGoogleLogin">
                <template #icon>
                  <ion-icon :icon="logoGoogle" class="text-[14px] text-meadow-text3" />
                </template>
                Continue with Google
              </BaseButton>
            </template>
          </div>
        </BaseModule>

        <p v-if="notice" class="border border-meadow-line bg-meadow-panel px-4 py-3 text-sm leading-6 text-meadow-text2">{{ notice }}</p>
        <p v-if="error" class="border border-[rgba(225,91,100,0.24)] bg-[rgba(225,91,100,0.08)] px-4 py-3 text-sm leading-6 text-red-300">{{ error }}</p>

        <template #footer>
          <button type="button" class="w-full text-center font-mono text-[12px] uppercase tracking-[0.12em] text-meadow-text2" @click="goToSignup">
            Need an account? <span class="text-meadow-text">Sign up</span>
          </button>
        </template>
      </AuthStageShell>
    </ion-content>
  </ion-page>
</template>

<script setup lang="ts">
import { IonContent, IonIcon, IonPage } from '@ionic/vue';
import { lockClosedOutline, logoGoogle, mailOutline } from 'ionicons/icons';
import { computed, reactive, ref } from 'vue';
import { useRoute, useRouter } from 'vue-router';
import AuthStageShell from '@/components/auth/AuthStageShell.vue';
import BaseButton from '@/components/base/BaseButton.vue';
import BaseModule from '@/components/base/BaseModule.vue';
import { TAB_PATHS } from '@/router/paths';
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
const showResetForm = ref(false);
const resetEmail = ref('');
const isResetting = ref(false);
const redirectQuery = computed(() => typeof route.query.redirect === 'string'
  ? { redirect: route.query.redirect }
  : undefined);

const resolveAuthenticatedPath = () => authStore.nextOnboardingPath || (typeof route.query.redirect === 'string'
  ? route.query.redirect
  : authStore.consumeAuthRedirect() || TAB_PATHS.explore);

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

const handleGoogleLogin = () => {
  error.value = '';
  notice.value = '';
  isSubmitting.value = true;

  authStore.persistAuthRedirect(typeof route.query.redirect === 'string' ? route.query.redirect : null);
  authStore.signInWithGoogle('/auth/login').catch((err: any) => {
    error.value = err?.message || 'Unable to start Google login.';
    isSubmitting.value = false;
  });
};

const handleSendReset = async () => {
  error.value = '';
  notice.value = '';

  if (!resetEmail.value.trim()) {
    error.value = 'Please enter your email address.';
    return;
  }

  isResetting.value = true;
  try {
    await authStore.sendPasswordReset(resetEmail.value);
    notice.value = 'Check your inbox — we sent a password reset link to ' + resetEmail.value.trim() + '.';
    showResetForm.value = false;
    resetEmail.value = '';
  } catch (err: any) {
    error.value = err?.message || 'Unable to send reset email. Try again.';
  } finally {
    isResetting.value = false;
  }
};

const cancelReset = () => {
  showResetForm.value = false;
  error.value = '';
  notice.value = '';
};

const handleForgotPassword = () => {
  error.value = '';
  notice.value = '';
  resetEmail.value = form.email;
  showResetForm.value = true;
};

const goToSignup = () => {
  router.push({ path: '/auth/signup', query: redirectQuery.value });
};
</script>
