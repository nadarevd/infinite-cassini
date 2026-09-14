<script setup lang="ts">
import { ChevronRight } from "@lucide/vue";

/**
 * The one line of guidance at the top of the map.
 *
 * A demo nobody can drive is a video. This says what to do next and gets out
 * of the way — it advances with the loop rather than sitting there as a
 * permanent instruction panel.
 */
defineProps<{ text: string; action?: string }>();
const emit = defineEmits<{ act: [] }>();
</script>

<template>
  <div class="coach m-glass">
    <p class="text">{{ text }}</p>
    <button v-if="action" class="action" @click="emit('act')">
      {{ action }}
      <ChevronRight :size="13" />
    </button>
  </div>
</template>

<style scoped>
.coach {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 10px 10px 10px 14px;
  border-radius: 17px;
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
