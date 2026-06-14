<template>
  <ion-content class="drop-seed-content" :fullscreen="true">
    <div class="min-h-full bg-meadow-bg px-3 pb-6 pt-4">
      <div class="flex justify-end">
        <button
          type="button"
          class="flex h-10 w-10 items-center justify-center border border-meadow-line bg-red-600/70 text-white transition hover:border-meadow-lineStrong hover:text-meadow-text active:scale-[0.98]"
          aria-label="Close drop seed modal"
          @click="dismiss"
        >
          <ion-icon :icon="closeOutline" class="text-[26px]" />
        </button>
      </div>

      <div class="mx-auto mt-4 max-w-[720px] space-y-4 pb-4">

        <!-- Seed limit usage bar (free users only) -->
        <div
          v-if="!premiumStore.isPremium"
          class="flex items-center gap-3 border border-meadow-line bg-meadow-panel px-4 py-3"
          :class="limitStatus.color === 'warn' ? 'border-orange-500/30 bg-orange-500/5' : limitStatus.color === 'full' ? 'border-red-500/30 bg-red-500/5' : ''"
        >
          <!-- pip track -->
          <div class="flex flex-1 items-center gap-1">
            <div
              v-for="i in FREE_ACTIVE_SEED_LIMIT"
              :key="i"
              class="h-1.5 flex-1 rounded-full transition-colors duration-300"
              :class="i <= activeSeedCount ? 'bg-meadow-lushBright' : 'bg-white/10'"
            />
          </div>
          <div class="shrink-0 font-mono text-[10px] uppercase tracking-[0.16em]" :class="limitStatus.textColor">
            {{ activeSeedCount }}/{{ FREE_ACTIVE_SEED_LIMIT }} active
          </div>
          <button
            type="button"
            class="shrink-0 border border-meadow-lushBright px-2 py-0.5 font-mono text-[9px] uppercase tracking-[0.18em] text-meadow-lushBright transition active:scale-[0.96]"
            @click="openUpsell('Unlock more active seeds with Meadow Plus')"
          >
            Plus
          </button>
        </div>

        <!-- Track info -->
        <BaseModule padding="p-0" surface-class="bg-meadow-canvas" border-class="border-meadow-lineStrong" :overflow-hidden="true">
          <div class="flex items-center justify-between border-b border-meadow-line px-4 py-2.5 font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">
            <span>Drop Seed</span>
            <span>Track Loaded</span>
          </div>

          <div class="grid grid-cols-[92px_minmax(0,1fr)] gap-4 px-4 py-4 sm:grid-cols-[108px_minmax(0,1fr)] sm:gap-5 sm:px-5 sm:py-5">
            <div class="h-[92px] w-[92px] flex-none overflow-hidden rounded-ss border border-meadow-line bg-black/40 sm:h-[108px] sm:w-[108px]">
              <img
                v-if="albumArtUrl"
                :src="albumArtUrl"
                :alt="props.track.title"
                class="h-full w-full object-cover"
              />
            </div>

            <div class="min-w-0 flex-1">
              <p class="font-mono text-[11px] uppercase tracking-[0.18em] text-meadow-text3">Selected Track</p>
              <h2 class="mt-2 font-mono text-[22px] font-semibold leading-[0.96] tracking-[-0.05em] text-meadow-text sm:text-[28px]">
                {{ props.track.title }}
              </h2>
              <p class="mt-2 text-[13px] leading-5 text-meadow-text2">
                {{ albumName }}
              </p>

              <div class="mt-4 flex items-center gap-3 border-t border-meadow-line pt-3">
                <div class="flex h-8 w-8 items-center justify-center overflow-hidden rounded-ss border border-meadow-line bg-white/[0.04]">
                  <img
                    v-if="albumArtUrl"
                    :src="albumArtUrl"
                    :alt="artistName"
                    class="h-full w-full object-cover"
                  />
                </div>
                <div class="min-w-0 text-[14px] font-medium text-meadow-text2">
                  {{ artistName }}
                </div>
              </div>
            </div>
          </div>
        </BaseModule>

        <!-- Expiry picker -->
        <BaseModule padding="p-0" surface-class="bg-meadow-panel" border-class="border-meadow-line" :overflow-hidden="true">
          <div class="flex items-center justify-between border-b border-meadow-line px-4 py-2.5 font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">
            <span>Seed Lifetime</span>
            <span>Expiry</span>
          </div>

          <div class="px-4 py-3">
            <!-- Free tier — locked -->
            <div v-if="!premiumStore.isPremium" class="flex items-center justify-between">
              <div class="flex items-center gap-2.5">
                <ion-icon :icon="timerOutline" class="text-[14px] text-meadow-text3" />
                <span class="text-[14px] text-meadow-text">{{ FREE_EXPIRY_DAYS }} days</span>
              </div>
              <button
                type="button"
                class="flex items-center gap-1.5 border border-meadow-lushBright/40 px-2.5 py-1 font-mono text-[9px] uppercase tracking-[0.18em] text-meadow-lushBright transition active:scale-[0.96]"
                @click="openUpsell('Extend your seed lifetime with Meadow Plus')"
              >
                <ion-icon :icon="lockClosedOutline" class="text-[10px]" />
                Unlock longer with Plus
              </button>
            </div>

            <!-- Premium tier — picker -->
            <div v-else class="flex items-center gap-2">
              <ion-icon :icon="timerOutline" class="shrink-0 text-[14px] text-meadow-lushBright" />
              <div class="flex flex-1 gap-1.5">
                <button
                  v-for="opt in PREMIUM_EXPIRY_OPTIONS"
                  :key="opt"
                  type="button"
                  class="flex-1 border py-2 font-mono text-[11px] uppercase tracking-[0.14em] transition active:scale-[0.96]"
                  :class="selectedExpiry === opt
                    ? 'border-meadow-lushBright bg-meadow-lushBright/10 text-meadow-lushBright'
                    : 'border-meadow-line text-meadow-text3 hover:border-meadow-lineStrong hover:text-meadow-text'"
                  @click="selectedExpiry = opt"
                >
                  {{ opt }}d
                </button>
              </div>
            </div>
          </div>
        </BaseModule>

        <!-- Note -->
        <BaseModule padding="p-0" surface-class="bg-meadow-panel" border-class="border-meadow-line" :overflow-hidden="true">
          <div class="flex items-center justify-between border-b border-meadow-line px-4 py-2.5 font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">
            <span>Context Note</span>
            <span>{{ message.length }}/220</span>
          </div>

          <div class="px-4 py-4 sm:px-5 sm:py-4">
            <textarea
              v-model="message"
              placeholder="Why are you planting this here?"
              rows="4"
              maxlength="220"
              class="min-h-[96px] w-full resize-none bg-transparent text-[15px] leading-6 text-meadow-text outline-none placeholder:text-meadow-text3"
            />

            <p class="mt-3 border-t border-meadow-line pt-3 font-mono text-[10px] uppercase tracking-[0.14em] text-meadow-text3">
              Leave context for the next listener.
            </p>
          </div>
        </BaseModule>

        <div class="flex justify-stretch sm:justify-end">
          <BaseButton :full-width="true" disposition="affirmative" size="lg" @click="confirmDrop">
            <template #icon>
              <ion-icon :icon="leafOutline" class="text-[16px] text-meadow-lushBright" />
            </template>
            Plant Seed Here
          </BaseButton>
        </div>
      </div>
    </div>
  </ion-content>
</template>

<script setup lang="ts">
import { IonContent, IonIcon, modalController } from '@ionic/vue';
import { computed, onMounted, ref } from 'vue';
import { closeOutline, leafOutline, lockClosedOutline, timerOutline } from 'ionicons/icons';
import BaseButton from '@/components/base/BaseButton.vue';
import BaseModule from '@/components/base/BaseModule.vue';
import MeadowPlusModal from '@/components/MeadowPlusModal.vue';
import type { MusicCatalogTrack } from '@/types/music';
import { usePremiumStore, FREE_ACTIVE_SEED_LIMIT, FREE_EXPIRY_DAYS, PREMIUM_EXPIRY_OPTIONS, type ExpiryDays } from '@/stores/premium';

const props = defineProps<{
  track: MusicCatalogTrack;
}>();

const premiumStore = usePremiumStore();

const message = ref('');
const activeSeedCount = ref(0);
const selectedExpiry = ref<ExpiryDays>(premiumStore.defaultExpiryDays);

const albumArtUrl = computed(() => props.track.album?.artworkUrl || '');
const albumName = computed(() => props.track.album?.title || 'Unknown release');
const artistName = computed(() => props.track.artists?.[0]?.name || 'Unknown artist');

const limitStatus = computed(() => {
  const ratio = activeSeedCount.value / FREE_ACTIVE_SEED_LIMIT;
  if (ratio >= 1) return { color: 'full', textColor: 'text-red-400' };
  if (ratio >= 0.6) return { color: 'warn', textColor: 'text-orange-400' };
  return { color: 'ok', textColor: 'text-meadow-text3' };
});

onMounted(async () => {
  activeSeedCount.value = await premiumStore.getActiveSeedCount();
});

const openUpsell = async (reason: string) => {
  const modal = await modalController.create({
    component: MeadowPlusModal,
    componentProps: { triggerReason: reason },
    initialBreakpoint: 0.92,
    breakpoints: [0, 0.92, 1],
    expandToScroll: false,
  });
  await modal.present();
};

const dismiss = () => modalController.dismiss(undefined, 'cancel');

const confirmDrop = () => {
  modalController.dismiss(
    {
      track: props.track,
      message: message.value,
      expiryDays: selectedExpiry.value,
    },
    'confirm',
  );
};
</script>

<style scoped>
ion-content {
  --background: var(--meadow-bg);
}
</style>
