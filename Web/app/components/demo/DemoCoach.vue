<script setup lang="ts">
import { X } from "@lucide/vue";
import { vGlass } from "~/utils/demoGlass";

/**
 * The guide card at the top left of the map (web Figma: "1 of 4").
 *
 * A demo nobody can drive is a video. This says what to do next and advances
 * with the loop rather than sitting there as a fixed tour; closing it hides
 * only the current step, so the next one still arrives when it is earned.
 *
 * Clear glass, as the app's explainer cards under the top bar, with more
 * smoke than the buttons: it holds sentences, and street labels refracting
 * through at the buttons' level fought the text.
 */
defineProps<{ step?: number; total?: number; title: string; text: string; action?: string }>();
const emit = defineEmits<{ act: []; close: [] }>();
</script>

<template>
  <section v-glass="{ radius: 20, fill: 'rgb(20 22 24 / 0.72)' }" class="coach m-lglass" role="status" aria-live="polite">
    <p v-if="step && total" class="step">{{ step }} of {{ total }}</p>
    <h2 class="title">{{ title }}</h2>
    <p class="text">{{ text }}</p>
    <button v-if="action" class="m-button m-button-primary action" @click="emit('act')">{{ action }}</button>
    <button class="close" aria-label="Hide this tip" @click="emit('close')">
      <X :size="15" :stroke-width="2.2" />
    </button>
  </section>
</template>

<style scoped>
.coach {
  position: relative;
  padding: 16px 44px 18px 18px;
  border-radius: 20px;
  color: var(--m-ink);
}

.step {
  margin: 0 0 6px;
  color: var(--m-ink-2);
  font-size: 12px;
  font-weight: 500;
  font-variant-numeric: tabular-nums;
}

.title {
  margin: 0;
  font-size: 20px;
  font-weight: 700;
  letter-spacing: -0.4px;
  line-height: 1.2;
}

.text {
  margin: 8px 0 0;
  color: rgb(235 235 245 / 0.78);
  font-size: 13.5px;
  line-height: 1.45;
}

.action {
  height: 32px;
  margin-top: 12px;
  font-size: 13px;
}

.close {
  position: absolute;
  top: 10px;
  right: 10px;
  display: grid;
  place-items: center;
  width: 28px;
  height: 28px;
  padding: 0;
  border: 0;
  border-radius: 50%;
  background: none;
  color: var(--m-ink-2);
  cursor: pointer;
  transition: color 150ms ease;
}

.close:hover {
  color: var(--m-ink);
}

.close:focus-visible {
  outline: 2px solid #0a84ff;
  outline-offset: 1px;
}

@media (max-width: 760px) {
  .coach {
    padding: 14px 40px 16px 16px;
  }
  .title {
    font-size: 18px;
  }
  .text {
    font-size: 13px;
  }
}
</style>
