<template>
  <div>
    <Analytics />
    <ion-app>
      <div class="box-border flex min-h-dvh w-full justify-center min-[835px]:px-6">
        <div class="relative min-h-dvh w-full max-w-[834px] overflow-hidden">
          <ion-router-outlet />
        </div>
      </div>
    </ion-app>
  </div>
</template>

<script setup lang="ts">
import { onMounted, onUnmounted } from 'vue';
import { IonApp, IonRouterOutlet } from '@ionic/vue';
import { App as CapApp } from '@capacitor/app';
import { Analytics } from '@vercel/analytics/vue';
import { usePremiumStore } from '@/stores/premium';

const premiumStore = usePremiumStore();
let appStateListener: (() => void) | null = null;

onMounted(async () => {
  // When the user returns from the system browser (e.g. after Stripe checkout),
  // refresh premium status so the app unlocks immediately without a full reload.
  const handle = await CapApp.addListener('appStateChange', ({ isActive }) => {
    if (isActive) {
      premiumStore.loadPremiumStatus().catch(() => {});
    }
  });
  appStateListener = () => handle.remove();
});

onUnmounted(() => {
  appStateListener?.();
});
</script>

<style scoped>
:global(html),
:global(body),
:global(#app) {
  min-height: 100%;
}

:global(body) {
  margin: 0;
}
</style>
