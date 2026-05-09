<template>
  <ion-page>
    <ion-content :fullscreen="true">
      <div class="relative min-h-full overflow-hidden bg-ss-bg font-sans">
        <div class="pointer-events-none absolute inset-0 overflow-hidden">
          <div class="absolute left-1/2 top-[-2rem] h-56 w-56 -translate-x-1/2 rounded-full bg-white/5 blur-3xl"></div>
          <div class="absolute bottom-12 right-[-3rem] h-44 w-44 rounded-full bg-ss-green/10 blur-3xl"></div>
        </div>

        <div class="relative mx-auto flex min-h-full max-w-[560px] flex-col px-5 pb-8 pt-6 sm:px-6">
          <header class="flex items-center gap-3">
            <div class="flex h-9 w-9 items-center justify-center rounded-2xl bg-white text-sm font-black text-black">S</div>
            <p class="text-sm font-medium tracking-[-0.01em] text-white">SoundSeed</p>
          </header>

          <div class="flex flex-1 flex-col justify-center gap-8 py-10">
            <div class="space-y-4 text-center sm:text-left">
              <p class="text-[11px] uppercase tracking-[0.24em] text-ss-text3">Real-world music discovery</p>
              <h1 class="text-[clamp(2.8rem,10vw,4.9rem)] font-bold leading-[0.92] tracking-[-0.07em] text-white">
                Walk into tracks, not forms.
              </h1>
              <p class="mx-auto max-w-[34rem] text-[15px] leading-7 text-ss-text2 sm:mx-0">
                Sign up with email or Google, finish the short setup, and get straight to the map. Music services can connect later.
              </p>
            </div>

            <div class="rounded-[32px] bg-[#0d0d0e] p-5 shadow-[0_30px_80px_rgba(0,0,0,0.45)] ring-1 ring-white/5">
              <div class="space-y-3">
                <button
                  type="button"
                  class="h-14 w-full rounded-full bg-white text-[15px] font-semibold text-black transition active:scale-[0.985]"
                  @click="goToLogin"
                >
                  Log in
                </button>
                <button
                  type="button"
                  class="h-14 w-full rounded-full bg-[#171717] text-[15px] font-semibold text-white shadow-[inset_0_1px_0_rgba(255,255,255,0.03)] transition active:scale-[0.985]"
                  @click="goToSignup"
                >
                  Sign up
                </button>
              </div>
            </div>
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
