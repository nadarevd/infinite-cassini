<script setup lang="ts">
import { ChevronRight } from "@lucide/vue";

/**
 * The one line of guidance at the top of the map.
 *
 * A demo nobody can drive is a video. This says what to do next and gets out
 * of the way — it advances with the loop rather than sitting there as a
 * permanent instruction panel.
 *
 * Liquid Glass, on the tab bar's settings: these are the two things floating
 * over the map, and one refracting while the other only blurred read as two
 * different apps. It keeps a tint the tab bar does without, because this one
 * carries a sentence at 12.5px rather than three short labels.
 */
defineProps<{ text: string; action?: string }>();
const emit = defineEmits<{ act: [] }>();
</script>

<template>
  <BaseLiquidGlass
    class="coach"
    :radius="17"
    :displacement="41"
    :blur="0"
    :saturation="150"
    :aberration="0"
    :elasticity="0.1"
    tint="color-mix(in srgb, var(--m-surface) 58%, transparent)"
  >
    <div class="coach-inner">
      <p class="text">{{ text }}</p>
      <button v-if="action" class="action" @click="emit('act')">
        {{ action }}
        <ChevronRight :size="13" />
      </button>
    </div>
  </BaseLiquidGlass>
</template>

<style scoped>
.coach {
  border-radius: 17px;
}

.coach :deep(.glass),
.coach :deep(.glass__warp) {
  border-radius: 17px !important;
}

.coach-inner {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 10px 10px 10px 14px;
}

.text {
  flex: 1;
  margin: 0;
  font-size: 12.5px;
  line-height: 1.45;
}

.action {
  display: flex;
  align-items: center;
  gap: 3px;
  flex-shrink: 0;
  padding: 7px 10px 7px 12px;
  border: 0;
  border-radius: 999px;
  background: var(--m-accent);
  color: var(--m-on-accent);
  font-family: inherit;
  font-size: 11.5px;
  font-weight: 600;
  cursor: pointer;
}
</style>
