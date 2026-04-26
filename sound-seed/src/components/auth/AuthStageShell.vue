<template>
  <div class="stage-shell">
    <header class="stage-header">
      <button v-if="backTo" type="button" class="stage-back" @click="handleBack">
        <ion-icon :icon="arrowBack" />
      </button>

      <div
        v-if="totalSteps > 0"
        class="stage-progress"
        :class="{ 'stage-progress--wide': !backTo }"
        :style="{ '--segments': String(totalSteps) }"
      >
        <span
          v-for="segment in totalSteps"
          :key="segment"
          class="stage-progress-segment"
          :class="{ active: segment <= currentStep }"
        />
      </div>
    </header>

    <div class="stage-copy">
      <p v-if="eyebrow" class="stage-eyebrow">{{ eyebrow }}</p>
      <h1 class="stage-title">{{ title }}</h1>
      <p v-if="subtitle" class="stage-subtitle">{{ subtitle }}</p>
    </div>

    <div class="stage-content">
      <slot />
    </div>

    <footer v-if="$slots.footer" class="stage-footer">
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
}>(), {
  subtitle: '',
  eyebrow: '',
  currentStep: 0,
  totalSteps: 0,
  backTo: null,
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

<style scoped>
.stage-shell {
  min-height: 100%;
  max-width: 540px;
  margin: 0 auto;
  padding: 24px 24px 32px;
  display: flex;
  flex-direction: column;
  gap: 24px;
}

.stage-header {
  display: flex;
  align-items: center;
  gap: 14px;
  min-height: 40px;
}

.stage-back {
  width: 40px;
  height: 40px;
  border: 0;
  border-radius: 999px;
  background: rgba(255, 255, 255, 0.05);
  color: white;
  display: flex;
  align-items: center;
  justify-content: center;
  font-size: 1.1rem;
}

.stage-progress {
  flex: 1;
  display: grid;
  grid-template-columns: repeat(var(--segments), minmax(0, 1fr));
  gap: 6px;
}

.stage-progress--wide {
  margin-left: 0;
}

.stage-progress-segment {
  height: 4px;
  border-radius: 999px;
  background: rgba(255, 255, 255, 0.1);
}

.stage-progress-segment.active {
  background: white;
}

.stage-copy {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.stage-eyebrow {
  margin: 0;
  color: var(--ss-text-3);
  font-size: 0.74rem;
  letter-spacing: 0.16em;
  text-transform: uppercase;
}

.stage-title {
  margin: 0;
  color: white;
  font-size: clamp(2rem, 5vw, 3.4rem);
  line-height: 0.98;
  letter-spacing: -0.05em;
  font-weight: 800;
}

.stage-subtitle {
  margin: 0;
  color: var(--ss-text-2);
  font-size: 1rem;
  line-height: 1.65;
}

.stage-content {
  display: flex;
  flex-direction: column;
  gap: 18px;
}

.stage-footer {
  margin-top: auto;
}

.stage-shell :deep(.auth-form),
.stage-shell :deep(.auth-stack) {
  display: flex;
  flex-direction: column;
  gap: 14px;
}

.stage-shell :deep(.auth-field) {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.stage-shell :deep(.auth-label) {
  color: var(--ss-text-2);
  font-size: 0.84rem;
}

.stage-shell :deep(.auth-input),
.stage-shell :deep(.auth-textarea),
.stage-shell :deep(.auth-select) {
  width: 100%;
  min-height: 56px;
  border-radius: 18px;
  border: 1px solid rgba(255, 255, 255, 0.08);
  background: rgba(255, 255, 255, 0.04);
  color: white;
  padding: 14px 16px;
  outline: none;
  box-shadow: none;
}

.stage-shell :deep(.auth-textarea) {
  min-height: 120px;
  resize: vertical;
}

.stage-shell :deep(.auth-select) {
  appearance: none;
}

.stage-shell :deep(.auth-input:focus),
.stage-shell :deep(.auth-textarea:focus),
.stage-shell :deep(.auth-select:focus) {
  border-color: rgba(255, 255, 255, 0.24);
  background: rgba(255, 255, 255, 0.06);
}

.stage-shell :deep(.auth-primary),
.stage-shell :deep(.auth-secondary),
.stage-shell :deep(.auth-option-card) {
  width: 100%;
  border: 0;
  border-radius: 22px;
  min-height: 58px;
  transition: transform 0.18s ease, opacity 0.18s ease, border-color 0.18s ease;
}

.stage-shell :deep(.auth-primary) {
  background: white;
  color: black;
  font-weight: 700;
}

.stage-shell :deep(.auth-secondary) {
  background: rgba(255, 255, 255, 0.04);
  color: white;
  border: 1px solid rgba(255, 255, 255, 0.08);
  font-weight: 700;
}

.stage-shell :deep(.auth-primary:active),
.stage-shell :deep(.auth-secondary:active),
.stage-shell :deep(.auth-option-card:active) {
  transform: scale(0.985);
}

.stage-shell :deep(.auth-primary:disabled),
.stage-shell :deep(.auth-secondary:disabled) {
  opacity: 0.6;
}

.stage-shell :deep(.auth-link) {
  border: 0;
  background: transparent;
  color: #7aa2ff;
  padding: 0;
  font-weight: 600;
  text-align: left;
}

.stage-shell :deep(.auth-divider) {
  display: grid;
  grid-template-columns: 1fr auto 1fr;
  align-items: center;
  gap: 10px;
  color: var(--ss-text-3);
  font-size: 0.72rem;
  letter-spacing: 0.16em;
  text-transform: uppercase;
}

.stage-shell :deep(.auth-divider span) {
  height: 1px;
  background: rgba(255, 255, 255, 0.08);
}

.stage-shell :deep(.auth-divider p),
.stage-shell :deep(.auth-muted),
.stage-shell :deep(.auth-error),
.stage-shell :deep(.auth-notice) {
  margin: 0;
}

.stage-shell :deep(.auth-muted) {
  color: var(--ss-text-2);
  line-height: 1.6;
}

.stage-shell :deep(.auth-error) {
  color: #fca5a5;
  line-height: 1.5;
}

.stage-shell :deep(.auth-notice) {
  color: #d4d4d8;
  line-height: 1.5;
}

.stage-shell :deep(.auth-option-grid) {
  display: grid;
  gap: 14px;
}

.stage-shell :deep(.auth-option-card) {
  text-align: left;
  padding: 18px;
  background: linear-gradient(180deg, rgba(255, 255, 255, 0.06), rgba(255, 255, 255, 0.03));
  border: 1px solid rgba(255, 255, 255, 0.08);
  color: white;
  display: grid;
  gap: 10px;
}

.stage-shell :deep(.auth-option-top) {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 14px;
}

.stage-shell :deep(.auth-option-icon) {
  width: 42px;
  height: 42px;
  border-radius: 14px;
  display: flex;
  align-items: center;
  justify-content: center;
  background: rgba(255, 255, 255, 0.06);
  font-size: 1.05rem;
}

.stage-shell :deep(.auth-option-title) {
  margin: 0;
  font-size: 1rem;
  font-weight: 700;
}

.stage-shell :deep(.auth-option-copy) {
  margin: 0;
  color: var(--ss-text-2);
  line-height: 1.55;
}

.stage-shell :deep(.auth-card) {
  border-radius: 24px;
  padding: 20px;
  border: 1px solid rgba(255, 255, 255, 0.08);
  background: rgba(255, 255, 255, 0.03);
}

.stage-shell :deep(.auth-chip-grid) {
  display: flex;
  flex-wrap: wrap;
  gap: 10px;
}

.stage-shell :deep(.auth-chip) {
  border: 1px solid rgba(255, 255, 255, 0.08);
  background: rgba(255, 255, 255, 0.03);
  color: var(--ss-text-2);
  border-radius: 999px;
  padding: 10px 14px;
}

.stage-shell :deep(.auth-chip.selected) {
  background: white;
  border-color: white;
  color: black;
}

.stage-shell :deep(.auth-inline-actions) {
  display: flex;
  gap: 12px;
}

@media (max-width: 640px) {
  .stage-shell {
    padding: 18px 18px 28px;
  }

  .stage-shell :deep(.auth-inline-actions) {
    flex-direction: column;
  }
}
</style>