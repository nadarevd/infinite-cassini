<template>
  <div class="relative min-h-full max-w-[560px] mx-auto px-5 pb-8 pt-5 font-sans sm:px-6">
    <div class="pointer-events-none absolute inset-0 overflow-hidden">
      <div class="absolute left-1/2 top-0 h-36 w-36 -translate-x-1/2 rounded-full bg-white/5 blur-3xl"></div>
      <div class="absolute right-0 top-16 h-40 w-40 rounded-full bg-ss-green/10 blur-3xl"></div>
    </div>

    <header class="relative flex min-h-10 items-center gap-3">
      <button
        v-if="props.backTo"
        type="button"
        class="flex h-10 w-10 items-center justify-center rounded-full bg-white/5 text-white transition active:scale-95"
        @click="handleBack"
      >
        <ion-icon :icon="arrowBack" />
      </button>

      <div
        v-if="props.totalSteps > 0"
        class="grid flex-1 gap-1.5"
        :style="{ gridTemplateColumns: `repeat(${props.totalSteps}, minmax(0, 1fr))` }"
      >
        <span
          v-for="segment in props.totalSteps"
          :key="segment"
          class="h-1.5 rounded-full transition-colors"
          :class="segment <= props.currentStep ? 'bg-white' : 'bg-white/10'"
        />
      </div>
    </header>

    <div
      class="relative mt-6 flex flex-col gap-2"
      :class="props.centered ? 'items-center text-center' : ''"
    >
      <p
        v-if="props.eyebrow"
        class="m-0 text-[11px] uppercase tracking-[0.22em] text-ss-text3"
      >
        {{ props.eyebrow }}
      </p>
      <h1 class="m-0 text-[clamp(2.05rem,5vw,3.35rem)] font-bold leading-none tracking-[-0.05em] text-white">
        {{ props.title }}
      </h1>
      <p
        v-if="props.subtitle"
        class="m-0 max-w-[34rem] text-[15px] leading-7 text-ss-text2"
      >
        {{ props.subtitle }}
      </p>
    </div>

    <div
      class="relative mt-6 flex flex-col gap-4"
      :class="props.centered ? 'mx-auto w-full max-w-[420px]' : ''"
    >
      <slot />
    </div>

    <footer
      v-if="$slots.footer"
      class="relative mt-6"
      :class="props.centered ? 'mx-auto w-full max-w-[420px]' : ''"
    >
      <slot name="footer" />
    </footer>
  </div>
</template>

<script setup lang="ts">
import { IonIcon } from '@ionic/vue';
import { arrowBack } from 'ionicons/icons';
import { useRouter } from 'vue-router';

const props = withDefaults(defineProps<{
  title: string;
  subtitle?: string;
  eyebrow?: string;
  currentStep?: number;
  totalSteps?: number;
  backTo?: string | null;
  centered?: boolean;
}>(), {
  subtitle: '',
  eyebrow: '',
  currentStep: 0,
  totalSteps: 0,
  backTo: null,
  centered: false,
});

const router = useRouter();

const handleBack = () => {
  if (props.backTo) {
    router.push(props.backTo);
    return;
  }

  router.back();
};
</script>
