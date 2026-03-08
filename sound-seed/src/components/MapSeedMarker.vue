<template>
  <div 
    class="seed-marker-wrapper group cursor-pointer transition-all duration-300 ease-out hover:scale-110 active:scale-95"
    :class="{ 'is-selected': isSelected }"
    @click="handleClick"
  >
    <!-- The Click Animation Layer -->
    <div 
      class="flex relative transition-all duration-250 ease-in-out"
    > 
      <div class="group relative min-w-32 w-fit flex">
        <!-- Main content or image here -->
        <img :src="props.properties.album_art_url" :alt="props.properties.track_name" class="relative max-w-[unset] w-12 rounded-sm" :class="{ '-top-2 w-16': isSelected }"/>
      </div>
    </div>
    
    <!-- Subtle Shadow -->
    <div class="absolute -bottom-1 left-1/2 -translate-x-1/2 w-4 h-1 bg-black/20 rounded-full blur-[2px] transition-all"
         :class="{ 'opacity-0 scale-50': isSelected }"></div>
  </div>
</template>

<script setup lang="ts">
import { ref, onMounted } from 'vue';

const props = defineProps<{
  seedId: string;
  properties: any;
}>();

const emit = defineEmits<{
  (e: 'click', seedId: string, props: any): void;
}>();

const isSelected = ref(false);

onMounted(() => {
  console.log('MapSeedMarker mounted with props:', props);
});

const handleClick = () => {
  isSelected.value = true;
  emit('click', props.seedId, props.properties);
  console.log('Marker clicked with seedId:', props.seedId, 'and properties:', props.properties);
  
  // Reset selected state after a short delay or when popup closes?
  // For now, we'll keep it "focused" for a bit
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
</style>
