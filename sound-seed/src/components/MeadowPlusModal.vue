<template>
  <ion-content class="meadow-plus-content" :fullscreen="true">
    <div class="min-h-full bg-meadow-bg pb-8 pt-4">
      <!-- Header -->
      <div class="flex items-center justify-between px-4 pb-4">
        <div class="flex items-center gap-2">
          <span class="font-mono text-[11px] uppercase tracking-[0.2em] text-meadow-lushBright">Meadow</span>
          <span class="border border-meadow-lushBright px-1.5 py-0.5 font-mono text-[9px] uppercase tracking-[0.2em] text-meadow-lushBright">Plus</span>
        </div>
        <button
          type="button"
          class="flex h-9 w-9 items-center justify-center border border-meadow-line bg-meadow-panel2 text-meadow-text3 transition active:scale-[0.96]"
          aria-label="Close"
          @click="dismiss"
        >
          <ion-icon :icon="closeOutline" class="text-[18px]" />
        </button>
      </div>

      <div class="px-4 space-y-5">
        <!-- Hero price block -->
        <BaseModule padding="p-0" surface-class="bg-meadow-canvas" border-class="border-meadow-lineStrong" :overflow-hidden="true">
          <div class="flex items-center justify-between border-b border-meadow-line px-4 py-2.5 font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">
            <span>Subscription</span>
            <span>Monthly</span>
          </div>
          <div class="px-4 py-5">
            <div class="flex items-end gap-2">
              <span class="text-[2.8rem] font-bold leading-none text-white">$5.99</span>
              <span class="mb-1 font-mono text-[11px] uppercase tracking-[0.14em] text-meadow-text3">CAD / month</span>
            </div>
            <p class="mt-2 text-[13px] leading-5 text-meadow-text2">
              Cancel anytime. No lock-in.
            </p>

            <div v-if="triggerReason" class="mt-4 border-t border-meadow-line pt-4">
              <p class="font-mono text-[11px] uppercase tracking-[0.14em] text-meadow-lushBright">{{ triggerReason }}</p>
            </div>
          </div>
        </BaseModule>

        <!-- Feature list -->
        <BaseModule padding="p-0" surface-class="bg-meadow-canvas" border-class="border-meadow-lineStrong" :overflow-hidden="true">
          <div class="border-b border-meadow-line px-4 py-2.5 font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">
            What you get
          </div>
          <ul class="divide-y divide-meadow-line">
            <li
              v-for="feature in features"
              :key="feature.label"
              class="flex items-start gap-3 px-4 py-3.5"
            >
              <ion-icon :icon="feature.icon" class="mt-0.5 shrink-0 text-[16px] text-meadow-lushBright" />
              <div class="min-w-0">
                <p class="text-[13px] font-medium leading-5 text-meadow-text">{{ feature.label }}</p>
                <p class="mt-0.5 text-[12px] leading-[1.45] text-meadow-text3">{{ feature.description }}</p>
              </div>
            </li>
          </ul>
        </BaseModule>

        <!-- CTA -->
        <div class="space-y-3">
          <BaseButton
            disposition="affirmative"
            size="lg"
            :full-width="true"
            :loading="premiumStore.isCheckingOut"
            :disabled="premiumStore.isCheckingOut || !isStripeReady"
            @click="handleUpgrade"
          >
            <template #icon>
              <ion-icon :icon="sparklesOutline" class="text-[14px]" />
            </template>
            {{ isStripeReady ? 'Upgrade to Meadow Plus' : 'Coming soon' }}
          </BaseButton>

          <p v-if="premiumStore.checkoutError" class="border border-[rgba(225,91,100,0.24)] bg-[rgba(225,91,100,0.08)] px-4 py-3 text-[13px] leading-5 text-red-300">
            {{ premiumStore.checkoutError }}
          </p>

          <p v-if="!isStripeReady" class="text-center font-mono text-[10px] uppercase tracking-[0.14em] text-meadow-text3">
            Payments are being set up — check back soon.
          </p>
        </div>
      </div>
    </div>
  </ion-content>
</template>

<script setup lang="ts">
import { IonContent, IonIcon, modalController } from '@ionic/vue';
import {
  closeOutline,
  leafOutline,
  timerOutline,
  statsChartOutline,
  musicalNotesOutline,
  colorPaletteOutline,
  sparklesOutline,
} from 'ionicons/icons';
import BaseButton from '@/components/base/BaseButton.vue';
import BaseModule from '@/components/base/BaseModule.vue';
import { usePremiumStore, FREE_ACTIVE_SEED_LIMIT, FREE_EXPIRY_DAYS } from '@/stores/premium';

const props = withDefaults(defineProps<{
  triggerReason?: string;
}>(), {
  triggerReason: undefined,
});

const premiumStore = usePremiumStore();

const isStripeReady = Boolean(import.meta.env.VITE_STRIPE_PRICE_ID);

const features = [
  {
    icon: leafOutline,
    label: 'More active seeds',
    description: `Unlimited seeds on the map at once. Free users are limited to ${FREE_ACTIVE_SEED_LIMIT}.`,
  },
  {
    icon: timerOutline,
    label: 'Longer seed lifetime',
    description: `Choose 7, 14, or 30-day expiry. Free seeds last ${FREE_EXPIRY_DAYS} days.`,
  },
  {
    icon: colorPaletteOutline,
    label: 'Seed & profile cosmetics',
    description: 'Unlock seed skins, profile themes, avatar frames, and seasonal drops.',
  },
  {
    icon: statsChartOutline,
    label: 'Advanced stats',
    description: 'Heatmaps, collection streaks, top discovery zones, and weekly recaps.',
  },
  {
    icon: musicalNotesOutline,
    label: 'Playlist generation',
    description: 'Turn your collected seeds into a YouTube Music playlist — weekly or custom.',
  },
  {
    icon: sparklesOutline,
    label: 'Plus profile badge',
    description: 'A visible Plus badge on your public profile and dropped seeds.',
  },
];

const dismiss = () => modalController.dismiss(undefined, 'cancel');

const handleUpgrade = async () => {
  if (!isStripeReady) return;
  await premiumStore.startCheckout();
};
</script>

<style scoped>
ion-content {
  --background: var(--meadow-bg);
}
</style>
