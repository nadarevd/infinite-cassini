<template>
  <ion-page>
    <ion-content :fullscreen="true">
      <div class="relative min-h-full overflow-hidden bg-meadow-bg font-sans">
        <div class="pointer-events-none absolute inset-0 overflow-hidden">
          <div class="absolute left-1/2 top-[-2rem] h-56 w-56 -translate-x-1/2 rounded-full bg-white/[0.04] blur-3xl"></div>
          <div class="absolute bottom-12 right-[-3rem] h-44 w-44 rounded-full bg-white/[0.03] blur-3xl"></div>
        </div>

        <div class="relative mx-auto flex min-h-full max-w-[560px] flex-col px-5 pb-6 pt-5 sm:px-6">
          <header class="flex items-center gap-3">
            <div class="flex h-9 w-9 items-center justify-center border border-meadow-line bg-meadow-panel text-xs font-black text-meadow-text">S</div>
            <p class="text-sm font-medium tracking-[-0.01em] text-meadow-text">SoundSeed</p>
          </header>

          <div class="flex flex-1 flex-col justify-center gap-6 py-8">
            <div class="space-y-4 text-center sm:text-left">
              <p class="font-mono text-[11px] uppercase tracking-[0.24em] text-meadow-text3">Real-world music discovery</p>
              <h1 class="text-[clamp(2.8rem,10vw,4.9rem)] font-semibold leading-[0.92] tracking-[-0.07em] text-meadow-text">
                Walk into tracks, not forms.
              </h1>
              <p class="mx-auto max-w-[34rem] text-[15px] leading-7 text-meadow-text2 sm:mx-0">
                Sign up with email or Google, finish the short setup, and get straight to the map. Music services can connect later.
              </p>
            </div>

            <BaseModule padding="p-0" surface-class="bg-meadow-canvas" border-class="border-meadow-lineStrong" :overflow-hidden="true">
              <div class="flex items-center justify-between border-b border-meadow-line px-4 py-2.5 font-mono text-[11px] uppercase tracking-[0.18em] text-meadow-text3">
                <span>Entry Point</span>
                <span>Choose Path</span>
              </div>

              <div class="grid gap-3 p-4 sm:p-5">
                <BaseButton disposition="affirmative" size="md" @click="goToLogin">
                  Log in
                </BaseButton>
                <BaseButton size="md" @click="goToSignup">
                  Sign up
                </BaseButton>
              </div>
            </BaseModule>
          </div>
        </div>
      </div>
    </ion-content>
  </ion-page>
</template>

<script setup lang="ts">
import { IonContent, IonPage } from '@ionic/vue';
import { computed } from 'vue';
import { useRoute, useRouter } from 'vue-router';
import BaseButton from '@/components/base/BaseButton.vue';
import BaseModule from '@/components/base/BaseModule.vue';

const route = useRoute();
const router = useRouter();

const redirectQuery = computed(() => typeof route.query.redirect === 'string'
  ? { redirect: route.query.redirect }
  : undefined);

const goToLogin = () => {
  router.push({ path: '/auth/login', query: redirectQuery.value });
};

const goToSignup = () => {
  router.push({ path: '/auth/signup', query: redirectQuery.value });
};
</script>
