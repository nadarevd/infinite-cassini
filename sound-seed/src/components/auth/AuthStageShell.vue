<template>
  <div class="relative mx-auto min-h-full max-w-[560px] px-5 pb-6 pt-4 font-sans sm:px-6">
    <div class="pointer-events-none absolute inset-0 overflow-hidden">
      <div class="absolute left-1/2 top-0 h-36 w-36 -translate-x-1/2 rounded-full bg-white/[0.04] blur-3xl"></div>
      <div class="absolute right-0 top-16 h-40 w-40 rounded-full bg-white/[0.03] blur-3xl"></div>
    </div>

    <header class="relative flex min-h-10 items-center gap-3">
      <button
        v-if="props.backTo"
        type="button"
        class="flex h-10 w-10 items-center justify-center border border-meadow-line bg-meadow-panel text-meadow-text3 transition hover:border-meadow-lineStrong hover:text-meadow-text active:scale-[0.98]"
        @click="handleBack"
      >
        <ion-icon :icon="arrowBack" />
      </button>

      <div
        v-if="props.totalSteps > 0"
        class="grid flex-1 gap-1 border border-meadow-line bg-meadow-canvas p-[2px]"
        :style="{ gridTemplateColumns: `repeat(${props.totalSteps}, minmax(0, 1fr))` }"
      >
        <span
          v-for="segment in props.totalSteps"
          :key="segment"
          class="h-1.5 transition-colors"
          :class="segment <= props.currentStep ? 'bg-meadow-text' : 'bg-white/[0.06]'"
        />
      </div>
    </header>

    <div
      class="relative mt-6 flex flex-col gap-2"
      :class="props.centered ? 'items-center text-center' : ''"
    >
      <p
        v-if="props.eyebrow"
        class="m-0 font-mono text-[11px] uppercase tracking-[0.22em] text-meadow-text3"
      >
        {{ props.eyebrow }}
      </p>
      <h1 class="m-0 font-mono text-[clamp(2.05rem,5vw,3.35rem)] font-bold leading-none tracking-[-0.05em] text-meadow-text">
        {{ props.title }}
      </h1>
      <p
        v-if="props.subtitle"
        class="m-0 max-w-[34rem] text-[14px] leading-6 text-meadow-text2"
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
