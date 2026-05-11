<template>
  <ion-page>
    <ion-content :fullscreen="true">
      <AuthStageShell
        eyebrow="Step 1 of 3"
        title="Sign up"
        subtitle="Create your SoundSeed account with email or Google."
        :current-step="1"
        :total-steps="3"
        back-to="/auth"
        centered
      >
        <BaseModule padding="p-0" surface-class="bg-meadow-canvas" border-class="border-meadow-lineStrong" :overflow-hidden="true">
          <div class="flex items-center justify-between border-b border-meadow-line px-4 py-2.5 font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">
            <span>Account Setup</span>
            <span>Step 01</span>
          </div>

          <div class="px-4 py-4 sm:px-5 sm:py-5">
            <form class="space-y-3" @submit.prevent="handleEmailSignup">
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
                  autocomplete="new-password"
                  placeholder="Password"
                />
              </div>

              <BaseButton disposition="affirmative" size="md" type="submit" :disabled="isSubmitting">
                {{ isSubmitting ? 'Creating account...' : 'Continue with Email' }}
              </BaseButton>
            </form>

            <div class="my-4 flex items-center gap-3 font-mono text-[10px] uppercase tracking-[0.18em] text-meadow-text3">
              <span class="h-px flex-1 bg-meadow-line"></span>
              <span>or</span>
              <span class="h-px flex-1 bg-meadow-line"></span>
            </div>

            <BaseButton size="md" @click="handleGoogleSignup">
              <template #icon>
                <ion-icon :icon="logoGoogle" class="text-[14px] text-meadow-text3" />
              </template>
              Continue with Google
            </BaseButton>
          </div>
        </BaseModule>

        <p class="text-center text-[13px] leading-6 text-meadow-text2">Email and Google both create a SoundSeed account and continue into the same setup flow.</p>
        <p v-if="notice" class="border border-meadow-line bg-meadow-panel px-4 py-3 text-sm leading-6 text-meadow-text2">{{ notice }}</p>
        <p v-if="error" class="border border-[rgba(225,91,100,0.24)] bg-[rgba(225,91,100,0.08)] px-4 py-3 text-sm leading-6 text-red-300">{{ error }}</p>

        <template #footer>
          <button type="button" class="w-full text-center font-mono text-[12px] uppercase tracking-[0.12em] text-meadow-text2" @click="goToLogin">
            Already have an account? <span class="text-meadow-text">Log in</span>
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

const resolveAuthenticatedPath = () => authStore.nextOnboardingPath || '/setup/onboarding';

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

const handleGoogleSignup = () => {
  error.value = '';
  notice.value = '';
  isSubmitting.value = true;

  authStore.persistAuthRedirect(typeof route.query.redirect === 'string' ? route.query.redirect : null);
  authStore.signInWithGoogle('/auth/signup').catch((err: any) => {
    error.value = err?.message || 'Unable to start Google signup.';
    isSubmitting.value = false;
  });
};

const goToLogin = () => {
  router.push({ path: '/auth/login', query: redirectQuery.value });
};
</script>
