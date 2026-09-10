<template>
  <AuthStageShell
    :eyebrow="currentDefinition.eyebrow || `Step ${currentStep} of ${totalSteps}`"
    :title="currentDefinition.title"
    :subtitle="currentDefinition.subtitle || ''"
    :current-step="currentStep"
    :total-steps="totalSteps"
    :back-to="isFirstStep ? backTo : null"
    :centered="centered"
  >
    <slot :name="currentSlotName" v-bind="slotScope" />

    <template #footer>
      <slot
        name="footer"
        v-bind="slotScope"
      >
        <div class="flex items-center gap-3">
          <BaseButton
            v-if="!isFirstStep"
            type="button"
            disposition="neutral"
            :disabled="busy"
            @click="goPrevious"
          >
            {{ currentDefinition.previousLabel || previousLabel }}
          </BaseButton>

          <BaseButton
            type="button"
            disposition="affirmative"
            :disabled="busy || !canContinue"
            :loading="busy"
            @click="goNext"
          >
            {{ currentDefinition.nextLabel || (isLastStep ? finishLabel : nextLabel) }}
          </BaseButton>
        </div>
      </slot>
    </template>
  </AuthStageShell>
</template>

<script setup lang="ts">
import { computed, ref, watch } from 'vue';
import AuthStageShell from '@/components/auth/AuthStageShell.vue';
import BaseButton from '@/components/base/BaseButton.vue';

type MultiStepDefinition = {
  title: string;
  subtitle?: string;
  eyebrow?: string;
  nextLabel?: string;
  previousLabel?: string;
};

type NavigationContext = {
  currentStep: number;
  totalSteps: number;
  isFirstStep: boolean;
  isLastStep: boolean;
  definition: MultiStepDefinition;
};

const props = withDefaults(defineProps<{
  steps: MultiStepDefinition[];
  step?: number;
  initialStep?: number;
  canContinue?: boolean;
  busy?: boolean;
  centered?: boolean;
  backTo?: string | null;
  nextLabel?: string;
  previousLabel?: string;
  finishLabel?: string;
  beforeNext?: (context: NavigationContext) => boolean | void | Promise<boolean | void>;
}>(), {
  step: undefined,
  initialStep: 1,
  canContinue: true,
  busy: false,
  centered: false,
  backTo: null,
  nextLabel: 'Continue',
  previousLabel: 'Back',
  finishLabel: 'Finish setup',
  beforeNext: undefined,
});

const emit = defineEmits<{
  (event: 'update:step', value: number): void;
  (event: 'step-change', value: number): void;
  (event: 'complete'): void;
}>();

const clampStep = (value: number) => {
  if (props.steps.length === 0) return 1;
  return Math.min(Math.max(value, 1), props.steps.length);
};

const internalStep = ref(clampStep(props.step ?? props.initialStep));

watch(() => props.step, (value) => {
  if (typeof value !== 'number') return;
  internalStep.value = clampStep(value);
});

watch(() => props.steps.length, () => {
  internalStep.value = clampStep(internalStep.value);
});

const setStep = (value: number) => {
  const nextStep = clampStep(value);
  if (nextStep === internalStep.value) return;

  internalStep.value = nextStep;
  emit('update:step', nextStep);
  emit('step-change', nextStep);
};

const currentStep = computed(() => clampStep(internalStep.value));
const totalSteps = computed(() => props.steps.length);
const currentDefinition = computed(() => props.steps[currentStep.value - 1] || {
  title: 'Setup',
});
const isFirstStep = computed(() => currentStep.value <= 1);
const isLastStep = computed(() => currentStep.value >= totalSteps.value);
const currentSlotName = computed(() => `step${currentStep.value}`);

const slotScope = computed(() => ({
  currentStep: currentStep.value,
  totalSteps: totalSteps.value,
  isFirstStep: isFirstStep.value,
  isLastStep: isLastStep.value,
  definition: currentDefinition.value,
  goNext,
  goPrevious,
  goToStep: setStep,
}));

async function goNext() {
  if (props.busy || !props.canContinue) return;

  const context: NavigationContext = {
    currentStep: currentStep.value,
    totalSteps: totalSteps.value,
    isFirstStep: isFirstStep.value,
    isLastStep: isLastStep.value,
    definition: currentDefinition.value,
  };

  if (props.beforeNext) {
    const result = await props.beforeNext(context);
    if (result === false) {
      return;
    }
  }

  if (isLastStep.value) {
    emit('complete');
    return;
  }

  setStep(currentStep.value + 1);
}

function goPrevious() {
  if (props.busy || isFirstStep.value) return;
  setStep(currentStep.value - 1);
}
</script>