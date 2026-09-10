<template>
  <ion-page>
    <ion-content :fullscreen="true">
      <AuthStageShell
        eyebrow="Password Reset"
        title="New password"
        centered
      >
        <BaseModule padding="p-0" surface-class="bg-meadow-canvas" border-class="border-meadow-lineStrong" :overflow-hidden="true">
          <div class="flex items-center justify-between border-b border-meadow-line px-4 py-2.5 font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">
            <span>Set Password</span>
            <span>Secure Entry</span>
          </div>

          <div class="px-4 py-4 sm:px-5 sm:py-5">
            <template v-if="!done">
              <form class="space-y-3" @submit.prevent="handleSubmit">
                <div class="flex h-11 items-center gap-3 border border-meadow-line bg-meadow-panel2 px-3">
                  <ion-icon :icon="lockClosedOutline" class="shrink-0 text-[14px] text-meadow-text3" />
                  <input
                    v-model="form.password"
                    class="h-full flex-1 bg-transparent text-[14px] text-meadow-text outline-none placeholder:text-meadow-text3"
                    type="password"
                    autocomplete="new-password"
                    placeholder="New password"
                  />
                </div>

                <div class="flex h-11 items-center gap-3 border border-meadow-line bg-meadow-panel2 px-3">
                  <ion-icon :icon="lockClosedOutline" class="shrink-0 text-[14px] text-meadow-text3" />
                  <input
                    v-model="form.confirm"
                    class="h-full flex-1 bg-transparent text-[14px] text-meadow-text outline-none placeholder:text-meadow-text3"
                    type="password"
                    autocomplete="new-password"
                    placeholder="Confirm new password"
                  />
                </div>

                <BaseButton disposition="affirmative" size="md" type="submit" :disabled="isSubmitting">
                  {{ isSubmitting ? 'Saving...' : 'Set new password' }}
                </BaseButton>
              </form>
            </template>

            <template v-else>
              <div class="space-y-3 py-1">
                <p class="text-[13px] leading-5 text-meadow-text2">
                  Your password has been updated. You can now log in with your new password.
                </p>
                <BaseButton disposition="affirmative" size="md" @click="goToLogin">
                  Go to log in
                </BaseButton>
              </div>
            </template>
          </div>
        </BaseModule>

        <p v-if="error" class="border border-[rgba(225,91,100,0.24)] bg-[rgba(225,91,100,0.08)] px-4 py-3 text-sm leading-6 text-red-300">{{ error }}</p>
        <p v-if="!hasSession && !done" class="border border-meadow-line bg-meadow-panel px-4 py-3 text-sm leading-6 text-meadow-text2">
          This link is invalid or has expired. Please request a new password reset.
        </p>
      </AuthStageShell>
    </ion-content>
  </ion-page>
</template>

<script setup lang="ts">
import { IonContent, IonIcon, IonPage } from '@ionic/vue';
import { lockClosedOutline } from 'ionicons/icons';
import { onMounted, reactive, ref } from 'vue';
import { useRouter } from 'vue-router';
import AuthStageShell from '@/components/auth/AuthStageShell.vue';
import BaseButton from '@/components/base/BaseButton.vue';
import BaseModule from '@/components/base/BaseModule.vue';
import { useAuthStore } from '@/stores/auth';

const authStore = useAuthStore();
const router = useRouter();

const form = reactive({ password: '', confirm: '' });
const error = ref('');
const isSubmitting = ref(false);
const done = ref(false);
const hasSession = ref(false);

onMounted(async () => {
  // Supabase injects the recovery token into the URL hash on redirect.
  // Calling initialize() here will pick up that session automatically.
  await authStore.initialize();
  hasSession.value = Boolean(authStore.user);
});

const handleSubmit = async () => {
  error.value = '';

  if (!form.password.trim()) {
    error.value = 'Please enter a new password.';
    return;
  }

  if (form.password.length < 6) {
    error.value = 'Password must be at least 6 characters.';
    return;
  }

  if (form.password !== form.confirm) {
    error.value = 'Passwords do not match.';
    return;
  }

  isSubmitting.value = true;
  try {
    await authStore.updatePassword(form.password);
    done.value = true;
  } catch (err: any) {
    error.value = err?.message || 'Unable to update password. The link may have expired.';
  } finally {
    isSubmitting.value = false;
  }
};

const goToLogin = () => {
  router.replace('/auth/login');
};
</script>
