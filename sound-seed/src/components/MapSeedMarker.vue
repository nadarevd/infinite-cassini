<template>
  <div 
    class="seed-marker-wrapper group"
    :class="[
      interactive ? 'cursor-pointer transition-all duration-200 ease-out hover:scale-[1.04] active:scale-[0.98]' : 'pointer-events-none',
      { 'is-selected': isSelected },
    ]"
    @click="handleClick"
  >
    <div class="relative flex items-start transition-all duration-200 ease-out">
      <div
        v-if="isHidden"
        class="relative flex h-[52px] w-[52px] items-center justify-center border border-meadow-lineStrong bg-meadow-canvas shadow-[0_12px_24px_rgba(0,0,0,0.28)]"
        :class="{ '-translate-y-1 scale-[1.04]': isSelected }"
      >
        <span class="pointer-events-none absolute inset-[3px] border border-white/[0.04]"></span>
        <div class="relative flex flex-col items-center gap-1">
          <div class="font-mono text-[10px] font-semibold uppercase tracking-[0.2em] bg-gradient-to-r from-meadow-lush to-meadow-lushBright bg-clip-text text-transparent">Seed</div>
          <div class="h-px w-5 bg-gradient-to-r from-meadow-lush/20 via-meadow-lushBright to-meadow-lush/20"></div>
        </div>
        <div v-if="distanceLabel" class="absolute left-1/2 top-full mt-1 -translate-x-1/2 whitespace-nowrap border border-meadow-line bg-meadow-panel px-2 py-[3px] font-mono text-[9px] font-medium uppercase tracking-[0.14em] text-meadow-text2 shadow-[0_6px_16px_rgba(0,0,0,0.22)]">
          {{ distanceLabel }}
        </div>
      </div>

      <div
        v-else
        class="relative flex h-[54px] w-[54px] items-center justify-center border border-meadow-lineStrong bg-meadow-canvas p-[3px] shadow-[0_12px_24px_rgba(0,0,0,0.28)]"
        :class="{ '-translate-y-1 scale-[1.05]': isSelected }"
      >
        <span class="pointer-events-none absolute inset-[3px] border border-white/[0.05]"></span>
        <img
          :src="props.properties.album_art_url"
          :alt="props.properties.track_name"
          class="relative h-full w-full object-cover"
        />
      </div>
    </div>
    
    <!-- Subtle Shadow -->
    <div class="absolute bottom-[8px] left-1/2 h-[3px] w-8 -translate-x-1/2 bg-black/25 blur-[2px] transition-all"
         :class="{ 'opacity-0 scale-50': isSelected }"></div>
  </div>
</template>

<script setup lang="ts">
import { computed, ref } from 'vue';

const props = defineProps<{
  seedId: string;
  properties: any;
  interactive?: boolean;
}>();

const emit = defineEmits<{
  (e: 'click', seedId: string, props: any): void;
}>();

const isSelected = ref(false);

const interactive = props.interactive ?? true;
const isHidden = computed(() => props.properties?.is_hidden === true || props.properties?.is_hidden === 'true');
const distanceLabel = computed(() => {
  const value = Number(props.properties?.distance_meters);
  if (!Number.isFinite(value)) return '';

  return `${Math.max(1, Math.round(value))} m`;
});

const handleClick = () => {
  if (!interactive) return;

  isSelected.value = true;
  emit('click', props.seedId, props.properties);

  setTimeout(() => {
    isSelected.value = false;
  }, 100);
};
</script>

<style scoped>
.seed-marker-wrapper {
  width: 88px;
  height: 84px;
  display: flex;
  align-items: flex-start;
  justify-content: center;
  overflow: visible;
}

@keyframes fade-in-marker {
  0% {
    opacity: 0;
  }

  100% {
    opacity: 1;
  }
}

.seed-marker-wrapper {
  animation: fade-in-marker 180ms ease-out forwards;
}

.pointer-events-none {
  animation: none;
}
</style>
