<template>
  <ion-page>
    <ion-content :fullscreen="true">
      <div class="relative h-full overflow-hidden bg-black font-sans">
        <img
          :src="loginHeroImage"
          alt="Meadow seed details preview"
          class="absolute inset-0 h-full w-full object-cover object-center"
        >

        <div class="pointer-events-none absolute inset-0 bg-[linear-gradient(180deg,rgba(0,0,0,0.2)_40%,rgba(0,0,0,1)_62%,rgba(0,0,0,1)_100%)]"></div>

        <div class="pointer-events-none absolute inset-0 overflow-hidden">
          <div class="absolute left-1/2 top-[-2.5rem] h-52 w-52 -translate-x-1/2 rounded-full bg-black/25 blur-3xl"></div>
          <div class="absolute bottom-12 right-[-3rem] h-44 w-44 rounded-full bg-black/35 blur-3xl"></div>
        </div>

        <!-- Top branding, absolutely positioned so it never interferes with flex layout -->
        <div class="absolute left-0 right-0 top-0 px-5 pt-6 sm:px-6">
          <header class="mx-auto flex max-w-[560px] items-center justify-between">
            <p class="font-mono text-[11px] uppercase tracking-[0.28em] text-white/70">Meadow</p>
            <p class="font-mono text-[10px] uppercase tracking-[0.2em] text-white/45">Music Discovery</p>
          </header>
        </div>

        <!-- Bottom content pinned over the opaque gradient -->
        <div class="absolute bottom-0 left-0 right-0 px-5 pb-8 sm:px-6 sm:pb-10">
          <div class="mx-auto max-w-[560px] space-y-5">
            <div class="space-y-1.5">
              <p class="font-mono text-[11px] uppercase tracking-[0.22em] text-white/50">Welcome to Meadow</p>
              <h1 class="max-w-[14ch] text-[48px] font-semibold leading-[0.92] tracking-[-0.04em] text-white">
                Songs grow where people go.
              </h1>
            </div>

            <BaseModule
              padding="p-0"
              surface-class="bg-black/60 backdrop-blur-sm"
              border-class="border-white/20"
              :overflow-hidden="true"
            >
              <div class="border-b border-white/15 px-4 py-2.5 font-mono text-[11px] uppercase tracking-[0.18em] text-white/55">
                Enter Meadow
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
import loginHeroImage from '@/assets/hero image.webp';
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
