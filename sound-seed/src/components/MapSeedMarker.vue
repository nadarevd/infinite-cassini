<template>
  <div 
    class="seed-marker-wrapper group"
    :class="[
      interactive ? 'cursor-pointer transition-all duration-300 ease-out hover:scale-110 active:scale-95' : 'pointer-events-none',
      { 'is-selected': isSelected },
    ]"
    @click="handleClick"
  >
    <div class="relative flex transition-all duration-250 ease-in-out">
      <div v-if="isHidden" class="relative flex h-14 w-14 items-center justify-center overflow-hidden rounded-[14px] border border-white/10 bg-[rgba(9,7,7,0.94)] shadow-[0_12px_28px_rgba(0,0,0,0.34)]" :class="{ '-top-2 scale-110': isSelected }">
        <div class="text-[10px] font-semibold uppercase tracking-[0.24em] text-ss-green">Seed</div>
        <div v-if="distanceLabel" class="absolute -bottom-3 left-1/2 -translate-x-1/2 whitespace-nowrap rounded-full border border-white/10 bg-black/70 px-2 py-1 text-[10px] font-semibold uppercase tracking-[0.18em] text-white">
          {{ distanceLabel }}
        </div>
      </div>

      <div v-else class="group relative min-w-0 w-fit flex">
        <img :src="props.properties.album_art_url" :alt="props.properties.track_name" class="relative max-w-[unset] w-12 rounded-sm shadow-[0_10px_24px_rgba(0,0,0,0.28)]" :class="{ '-top-2 w-16': isSelected }"/>
      </div>
    </div>
    
    <!-- Subtle Shadow -->
    <div class="absolute -bottom-1 left-1/2 -translate-x-1/2 w-4 h-1 bg-black/20 rounded-full blur-[2px] transition-all"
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
  transform: translate(-50%, -100%); /* Center horizontally, bottom-aligned */
  width: 40px;
  height: 40px;
  display: flex;
  align-items: center;
  justify-content: center;
}

@keyframes bounce-in {
  0% { transform: scale(0); opacity: 0; }
  50% { transform: scale(1.2); }
  100% { transform: scale(1); opacity: 1; }
}

.seed-marker-wrapper {
  animation: bounce-in 0.5s ease-out forwards;
}

.pointer-events-none {
  animation: none;
}
</style>
