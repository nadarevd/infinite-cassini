<template>
  <ion-page>
    <ion-content :fullscreen="true" :style="{ '--background': 'var(--ss-bg)' }">
      <div class="min-h-full bg-ss-bg px-[10px] pt-6 pb-[120px] sm:px-3">
        <div class="mx-auto flex max-w-[720px] flex-col gap-6 sm:gap-7">
          <div class="flex items-center justify-start">
            <button
              class="inline-flex min-h-[42px] items-center justify-center gap-2 border border-ss-hairline bg-ss-surface px-4 text-ss-text transition duration-150 active:scale-[0.98]"
              type="button"
              @click="router.push('/tabs/profile')"
            >
              <ion-icon :icon="arrowBackOutline" />
              <span>Back to profile</span>
            </button>
          </div>

          <section class="space-y-4">
            <BaseHeader title="ACCOUNT DETAILS" />
            <BaseModule surface-class="bg-ss-surface" border-class="border-ss-hairline">
              <form class="grid grid-cols-1 gap-3.5 sm:grid-cols-2" @submit.prevent="saveAccountDetails">
                <label class="flex flex-col gap-2 sm:col-span-2">
                  <span class="text-[0.72rem] uppercase tracking-[0.12em] text-ss-text3">Email</span>
                  <input :value="user?.email || ''" class="w-full border border-ss-hairline bg-white/[0.03] px-[14px] py-3 text-ss-text2 outline-none" type="email" readonly />
                </label>

                <label class="flex flex-col gap-2">
                  <span class="text-[0.72rem] uppercase tracking-[0.12em] text-ss-text3">First name</span>
                  <input v-model="form.firstName" class="w-full border border-ss-hairline bg-white/[0.03] px-[14px] py-3 text-ss-text outline-none transition duration-150 focus:border-white/20" type="text" autocomplete="given-name" placeholder="First name" />
                </label>

                <label class="flex flex-col gap-2">
                  <span class="text-[0.72rem] uppercase tracking-[0.12em] text-ss-text3">Last name</span>
                  <input v-model="form.lastName" class="w-full border border-ss-hairline bg-white/[0.03] px-[14px] py-3 text-ss-text outline-none transition duration-150 focus:border-white/20" type="text" autocomplete="family-name" placeholder="Last name" />
                </label>

                <label class="flex flex-col gap-2">
                  <span class="text-[0.72rem] uppercase tracking-[0.12em] text-ss-text3">Birthday</span>
                  <input v-model="form.birthdate" class="w-full border border-ss-hairline bg-white/[0.03] px-[14px] py-3 text-ss-text outline-none transition duration-150 focus:border-white/20" type="date" />
                </label>

                <div class="flex flex-col gap-2">
                  <span class="text-[0.72rem] uppercase tracking-[0.12em] text-ss-text3">Joined</span>
                  <div class="w-full border border-ss-hairline bg-white/[0.03] px-[14px] py-3 text-ss-text2">{{ joinedLabel }}</div>
                </div>

                <div class="flex flex-col gap-3 sm:col-span-2 sm:flex-row sm:items-center sm:justify-between">
                  <div>
                    <p v-if="saveError" class="text-[0.86rem] leading-[1.6] text-[#fda4af]">{{ saveError }}</p>
                    <p v-else-if="saveSuccess" class="text-[0.86rem] leading-[1.6] text-ss-green">{{ saveSuccess }}</p>
                  </div>

                  <button
                    class="inline-flex min-h-[42px] items-center justify-center gap-2 border border-[#f6f2f2] bg-[#f6f2f2] px-4 font-semibold text-[#090707] transition duration-150 active:scale-[0.98] disabled:opacity-70"
                    type="submit"
                    :disabled="isSaving"
                  >
                    {{ isSaving ? 'Saving account...' : 'Save account details' }}
                  </button>
                </div>
              </form>
            </BaseModule>
          </section>

          <section class="space-y-4">
            <BaseHeader title="APP CONTROLS" />
            <BaseModule surface-class="bg-ss-surface" border-class="border-ss-hairline">
              <div class="grid gap-3">
                <div class="flex flex-col gap-3 border border-ss-hairline bg-white/[0.03] p-[14px] sm:flex-row sm:items-center sm:justify-between sm:gap-4">
                  <div class="min-w-0">
                    <p class="text-[0.9rem] text-white">Auto gather</p>
                    <p class="mt-1.5 text-[0.85rem] leading-[1.6] text-ss-text2">Collect nearby seeds automatically when you move into range.</p>
                  </div>
                  <BaseToggle
                    :model-value="seedStore.autoCollectEnabled"
                    aria-label="Toggle auto gather"
                    @update:model-value="seedStore.autoCollectEnabled = $event"
                  />
                </div>

                <div class="flex flex-col gap-3 border border-ss-hairline bg-white/[0.03] p-[14px] sm:flex-row sm:items-center sm:justify-between sm:gap-4">
                  <div class="min-w-0">
                    <p class="text-[0.9rem] text-white">Public profile editor</p>
                    <p class="mt-1.5 text-[0.85rem] leading-[1.6] text-ss-text2">Open the public profile surface to change banner, avatar, albums, handle, and bio.</p>
                  </div>
                  <button
                    class="inline-flex min-h-[42px] items-center justify-center gap-2 border border-ss-hairline bg-ss-surface px-4 text-ss-text transition duration-150 active:scale-[0.98]"
                    type="button"
                    @click="router.push('/profile/edit')"
                  >
                    <ion-icon :icon="openOutline" />
                    <span>Open editor</span>
                  </button>
                </div>

                <!-- Dev-only: Meadow Plus toggle -->
                <div class="flex flex-col gap-3 border border-meadow-lushBright/20 bg-meadow-lushBright/5 p-[14px] sm:flex-row sm:items-center sm:justify-between sm:gap-4">
                  <div class="min-w-0">
                    <div class="flex items-center gap-2">
                      <p class="text-[0.9rem] text-white">Meadow Plus</p>
                      <span class="border border-meadow-lushBright px-1.5 py-0.5 font-mono text-[8px] uppercase tracking-[0.2em] text-meadow-lushBright">Dev toggle</span>
                    </div>
                    <p class="mt-1.5 text-[0.85rem] leading-[1.6] text-ss-text2">
                      {{ premiumStore.isPremium ? 'Premium features active.' : 'Enable to preview premium features.' }}
                      Remove this toggle before shipping.
                    </p>
                  </div>
                  <BaseToggle
                    :model-value="premiumStore.isPremium"
                    aria-label="Toggle Meadow Plus (dev)"
                    @update:model-value="premiumStore.devTogglePremium($event)"
                  />
                </div>
              </div>
            </BaseModule>
          </section>

          <section class="space-y-4">
            <BaseHeader title="SESSION" />
            <BaseModule surface-class="bg-ss-surface" border-class="border-ss-hairline">
              <div class="grid gap-3">
                <div class="flex flex-col gap-3 border border-ss-hairline bg-white/[0.03] p-[14px] sm:flex-row sm:items-center sm:justify-between sm:gap-4">
                  <div class="min-w-0">
                    <p class="text-[0.9rem] text-[#fda4af]">Delete account</p>
                    <p class="mt-1.5 text-[0.85rem] leading-[1.6] text-ss-text2">This still needs a secure server-side workflow before it should be exposed in the app.</p>
                  </div>
                  <span class="whitespace-nowrap border border-[rgba(248,113,113,0.24)] bg-white/[0.03] px-[10px] py-2 text-[0.72rem] uppercase tracking-[0.12em] text-[#fda4af]">Not live</span>
                </div>
              </div>

              <button
                class="mt-[18px] inline-flex min-h-[42px] w-full items-center justify-center gap-2 border border-[rgba(248,113,113,0.24)] bg-[rgba(127,29,29,0.18)] px-4 text-[#fca5a5] transition duration-150 active:scale-[0.98]"
                type="button"
                @click="handleLogout"
              >
                <ion-icon :icon="logOutOutline" />
                <span>Log out</span>
              </button>
            </BaseModule>
          </section>
        </div>
      </div>
    </ion-content>
  </ion-page>
</template>

<script setup lang="ts">
import { IonContent, IonIcon, IonPage } from '@ionic/vue';
import { arrowBackOutline, logOutOutline, openOutline } from 'ionicons/icons';
import { storeToRefs } from 'pinia';
import { computed, reactive, ref, watch } from 'vue';
import { useRouter } from 'vue-router';
import BaseHeader from '@/components/base/BaseHeader.vue';
import BaseModule from '@/components/base/BaseModule.vue';
import BaseToggle from '@/components/base/BaseToggle.vue';
import { useAuthStore } from '@/stores/auth';
import { useSeedStore } from '@/stores/seeds';
import { usePremiumStore } from '@/stores/premium';

const authStore = useAuthStore();
const seedStore = useSeedStore();
const premiumStore = usePremiumStore();
const router = useRouter();

const { user, profile, displayName } = storeToRefs(authStore);

const form = reactive({
  firstName: '',
  lastName: '',
  birthdate: '',
});

const isSaving = ref(false);
const saveError = ref('');
const saveSuccess = ref('');

const joinedLabel = computed(() => {
  const value = profile.value?.created_at;
  if (!value) return 'Unknown';

  return new Date(value).toLocaleDateString('en-US', {
    month: 'long',
    day: 'numeric',
    year: 'numeric',
  });
});

const populateForm = () => {
  form.firstName = profile.value?.first_name || '';
  form.lastName = profile.value?.last_name || '';
  form.birthdate = profile.value?.birthdate || '';
};

const saveAccountDetails = async () => {
  saveError.value = '';
  saveSuccess.value = '';

  if (!form.firstName.trim() || !form.lastName.trim()) {
    saveError.value = 'First and last name are required.';
    return;
  }

  if (!form.birthdate) {
    saveError.value = 'Birthday is required.';
    return;
  }

  isSaving.value = true;

  try {
    await authStore.updateAccountDetails({
      first_name: form.firstName.trim(),
      last_name: form.lastName.trim(),
      birthdate: form.birthdate,
    });
    saveSuccess.value = 'Account details updated.';
  } catch (error: any) {
    saveError.value = error?.message || 'Unable to save account details.';
  } finally {
    isSaving.value = false;
  }
};

const handleLogout = async () => {
  await authStore.signOut();
  router.replace('/auth');
};

watch(() => profile.value, () => {
  populateForm();
}, { immediate: true });
</script>