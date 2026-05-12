<template>
  <ion-page>
    <ion-content :fullscreen="true">
      <BaseMultiStep
        v-model:step="currentStep"
        :steps="steps"
        :can-continue="canContinue"
        :busy="isSaving"
        back-to="/auth/signup"
        :before-next="clearStepError"
        @complete="completeSetup"
      >
        <template #step1>
          <OnboardingWelcomeStep />
        </template>

        <template #step2>
          <OnboardingBasicsStep
            :display-name="draft.displayName"
            :handle="draft.handle"
            :normalized-handle="normalizedHandle"
            :account-label="accountLabel"
            @update:display-name="draft.displayName = $event"
            @update:handle="draft.handle = $event"
          />
        </template>

        <template #step3>
          <OnboardingProfileStep
            :first-name="draft.firstName"
            :last-name="draft.lastName"
            :birthdate="draft.birthdate"
            :status-text="draft.statusText"
            :bio="draft.bio"
            @update:first-name="draft.firstName = $event"
            @update:last-name="draft.lastName = $event"
            @update:birthdate="draft.birthdate = $event"
            @update:status-text="draft.statusText = $event"
            @update:bio="draft.bio = $event"
          />
        </template>

        <template #step4>
          <OnboardingTasteStep
            :favorite-genres="draft.favoriteGenres"
            :discovery-modes="draft.discoveryModes"
            :favorite-artists-text="draft.favoriteArtistsText"
            :notes="draft.notes"
            :energy-level="draft.energyLevel"
            :favorite-decade="draft.favoriteDecade"
            @toggle-genre="toggleChoice(draft.favoriteGenres, $event)"
            @toggle-discovery-mode="toggleChoice(draft.discoveryModes, $event)"
            @update:favorite-artists-text="draft.favoriteArtistsText = $event"
            @update:notes="draft.notes = $event"
            @update:energy-level="draft.energyLevel = $event"
            @update:favorite-decade="draft.favoriteDecade = $event"
          />
        </template>

        <template #step5>
          <OnboardingLocationStep
            :permission-state="locationState"
            :location-label="locationLabel"
            :error-message="locationErrorMessage"
            :requesting="isRequestingLocation"
            @request-location="requestLocation"
          />
        </template>

        <template #footer="{ goPrevious, goNext, isFirstStep, isLastStep }">
          <div class="space-y-3">
            <p v-if="stepError" class="border border-[rgba(225,91,100,0.24)] bg-[rgba(225,91,100,0.08)] px-4 py-3 text-sm leading-6 text-red-300">{{ stepError }}</p>

            <div class="flex items-center gap-3">
              <BaseButton
                v-if="!isFirstStep"
                type="button"
                disposition="neutral"
                :disabled="isSaving"
                @click="goPrevious"
              >
                Back
              </BaseButton>

              <BaseButton
                type="button"
                disposition="affirmative"
                :loading="isSaving"
                :disabled="isSaving || !canContinue"
                @click="goNext"
              >
                {{ isLastStep ? 'Start planting' : steps[currentStep - 1]?.nextLabel || 'Continue' }}
              </BaseButton>
            </div>

            <p v-if="currentStep === 5" class="text-[12px] leading-5 text-meadow-text2">You can finish without granting location access. The map will request it again when needed.</p>
          </div>
        </template>
      </BaseMultiStep>
    </ion-content>
  </ion-page>
</template>

<script setup lang="ts">
import { IonContent, IonPage } from '@ionic/vue';
import { computed, reactive, ref } from 'vue';
import { storeToRefs } from 'pinia';
import { useRouter } from 'vue-router';
import BaseButton from '@/components/base/BaseButton.vue';
import BaseMultiStep from '@/components/base/BaseMultiStep.vue';
import OnboardingBasicsStep from '@/components/auth/OnboardingBasicsStep.vue';
import OnboardingLocationStep from '@/components/auth/OnboardingLocationStep.vue';
import OnboardingProfileStep from '@/components/auth/OnboardingProfileStep.vue';
import OnboardingTasteStep from '@/components/auth/OnboardingTasteStep.vue';
import OnboardingWelcomeStep from '@/components/auth/OnboardingWelcomeStep.vue';
import { useLocation } from '@/composables/useLocation';
import { useAuthStore } from '@/stores/auth';
import type { AccountProfileInput, TasteProfileInput } from '@/types/account';

const authStore = useAuthStore();
const router = useRouter();
const { user, profile, publicProfile, displayName, avatarUrl } = storeToRefs(authStore);
const { getCurrentPosition, error: locationError } = useLocation();

const normalizeHandle = (value: string | null | undefined) => {
  const normalized = (value || '')
    .toLowerCase()
    .trim()
    .replace(/['’]/g, '')
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '')
    .slice(0, 32);

  return normalized || 'listener';
};

const seedHandle = publicProfile.value?.handle || normalizeHandle(displayName.value || user.value?.email?.split('@')[0] || 'listener');

const draft = reactive({
  displayName: publicProfile.value?.display_name || displayName.value || '',
  handle: seedHandle,
  firstName: profile.value?.first_name || '',
  lastName: profile.value?.last_name || '',
  birthdate: profile.value?.birthdate || '',
  statusText: publicProfile.value?.status_text || '',
  bio: publicProfile.value?.bio || '',
  favoriteGenres: profile.value?.taste_profile?.favorite_genres ? [...profile.value.taste_profile.favorite_genres] : [] as string[],
  discoveryModes: profile.value?.taste_profile?.discovery_modes ? [...profile.value.taste_profile.discovery_modes] : [] as string[],
  favoriteArtistsText: profile.value?.taste_profile?.favorite_artists?.join(', ') || '',
  notes: profile.value?.taste_profile?.notes || '',
  energyLevel: profile.value?.taste_profile?.energy_level || null as string | null,
  favoriteDecade: profile.value?.taste_profile?.favorite_decade || null as string | null,
});

const steps = [
  {
    eyebrow: 'Welcome',
    title: 'Thank you for testing',
    subtitle: 'Read this before you start — it will only take a moment.',
    nextLabel: 'Got it, let\'s go',
  },
  {
    eyebrow: 'Onboarding / 01',
    title: 'Claim your public profile',
    subtitle: 'Start with the name and handle people will see when they discover one of your seeds.',
    nextLabel: 'Continue to details',
  },
  {
    eyebrow: 'Onboarding / 02',
    title: 'Shape the account',
    subtitle: 'Let\'s add some details to your profile. You can always change these later, so no pressure to get it perfect.',
    nextLabel: 'Continue to taste',
  },
  {
    eyebrow: 'Onboarding / 03',
    title: 'Tune your taste signal',
    subtitle: 'Experimental: This will help us understand your music preferences and improve your discovery experience.',
    nextLabel: 'Continue to location',
  },
  {
    eyebrow: 'Onboarding / 04',
    title: 'Enable nearby discovery',
    subtitle: 'Location powers the map-first experience. Grant it now or finish setup and decide later.',
    nextLabel: 'Start planting',
  },
];

const currentStep = ref(1);
const isSaving = ref(false);
const stepError = ref('');
const isRequestingLocation = ref(false);
const locationState = ref<'idle' | 'requesting' | 'granted' | 'fallback'>('idle');
const locationLabel = ref('');
const locationErrorMessage = ref('');

const normalizedHandle = computed(() => normalizeHandle(draft.handle));
const accountLabel = computed(() => user.value?.email || 'Connected account');
const savedAvatarUrl = computed(() => publicProfile.value?.avatar_url || profile.value?.avatar_url || avatarUrl.value || null);
const currentTasteArtistList = computed(() => draft.favoriteArtistsText
  .split(',')
  .map(value => value.trim())
  .filter(Boolean));

const canContinue = computed(() => {
  if (currentStep.value === 1) {
    // Welcome step — always continuable
    return true;
  }

  if (currentStep.value === 2) {
    return draft.displayName.trim().length > 1 && normalizedHandle.value.length >= 3;
  }

  if (currentStep.value === 3) {
    return Boolean(draft.firstName.trim() && draft.lastName.trim() && draft.birthdate);
  }

  if (currentStep.value === 4) {
    return draft.favoriteGenres.length > 0 && draft.discoveryModes.length > 0;
  }

  return true;
});

const clearStepError = () => {
  stepError.value = '';
  return true;
};

const toggleChoice = (collection: string[], value: string) => {
  const index = collection.indexOf(value);

  if (index >= 0) {
    collection.splice(index, 1);
    return;
  }

  collection.push(value);
};

const requestLocation = async () => {
  isRequestingLocation.value = true;
  locationState.value = 'requesting';
  locationErrorMessage.value = '';

  try {
    const position = await getCurrentPosition();

    if (locationError.value) {
      locationState.value = 'fallback';
      locationErrorMessage.value = locationError.value;
    } else {
      locationState.value = 'granted';
    }

    if (position) {
      locationLabel.value = `Lat ${position.latitude.toFixed(4)}, Lng ${position.longitude.toFixed(4)}`;
    }
  } catch (error: any) {
    locationState.value = 'fallback';
    locationErrorMessage.value = error?.message || 'Unable to request location right now.';
  } finally {
    isRequestingLocation.value = false;
  }
};

const completeSetup = async () => {
  stepError.value = '';
  isSaving.value = true;

  const accountPayload: AccountProfileInput = {
    display_name: draft.displayName.trim(),
    first_name: draft.firstName.trim(),
    last_name: draft.lastName.trim(),
    birthdate: draft.birthdate || null,
    avatar_url: savedAvatarUrl.value,
  };

  const tastePayload: TasteProfileInput = {
    favorite_genres: [...draft.favoriteGenres],
    favorite_artists: currentTasteArtistList.value,
    discovery_modes: [...draft.discoveryModes],
    energy_level: draft.energyLevel,
    favorite_decade: draft.favoriteDecade === 'Any' ? null : draft.favoriteDecade,
    notes: draft.notes.trim() || null,
  };

  try {
    await authStore.updateAccountProfile(accountPayload);
    await authStore.updatePublicProfile({
      handle: draft.handle.trim(),
      display_name: draft.displayName.trim(),
      avatar_url: savedAvatarUrl.value,
      banner_url: publicProfile.value?.banner_url || null,
      status_text: draft.statusText.trim() || null,
      bio: draft.bio.trim() || null,
      favorite_albums: publicProfile.value?.favorite_albums || [],
      show_provider_connections: publicProfile.value?.show_provider_connections ?? true,
    });
    await authStore.saveTasteProfile(tastePayload);
    await authStore.completeOnboarding();
    await router.replace('/tabs/tab1');
  } catch (error: any) {
    stepError.value = error?.message || 'Unable to finish onboarding right now.';

    if (typeof stepError.value === 'string' && stepError.value.toLowerCase().includes('handle')) {
      currentStep.value = 1;
    }
  } finally {
    isSaving.value = false;
  }
};
</script>