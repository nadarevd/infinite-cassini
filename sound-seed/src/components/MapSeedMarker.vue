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
      <!-- <svg width="30" height="30" viewBox="0 0 15 15" fill="none" xmlns="http://www.w3.org/2000/svg">
        <path d="M12.5 2.5C10.5 1.5 6.5 2 4 4.5C1.5 7 1 11 2 13C4 14 8 13.5 10.5 11C13 8.5 13.5 4.5 12.5 2.5ZM5.5 10C4.5 9 4.2 7.5 4.5 6.5C5.5 6.2 7 6.5 8 7.5C9 8.5 9.3 10 9 11C8 11.3 6.5 11 5.5 10Z" fill="#7B5836"/>
      </svg> -->
      <!-- <img :src="props.properties.album_art_url" :alt="props.properties.track_name" class="relative max-w-[unset] w-12 rounded-sm" :class="{ '-top-2 w-16': isSelected }"/>
      <div class="bg-black/30 rounded-sm px-4 py-2 ">
        <div class="flex flex-col gap-2">
          <div class="text-sm font-semibold text-white text-nowrap" :class="{ 'text-lg': isSelected }">{{ props.properties.track_name }}</div>
          <div class="text-xs text-gray-300 text-nowrap" :class="{ 'text-sm': isSelected }">{{ props.properties.artist_name }}</div>
        </div>
      </div> -->
      <div class="group relative min-w-32 w-fit flex">
        <!-- Main content or image here -->
        <img :src="props.properties.album_art_url" :alt="props.properties.track_name" class="relative max-w-[unset] w-12 rounded-sm" :class="{ '-top-2 w-16': isSelected }"/>

        <!-- The sliding element -->
        <div class="absolute bottom-0 left-12 right-0 transform translate-y-full group-hover:translate-y-0 group-hover:opacity-100 opacity-0 transition-all duration-300 ease-in-out text-white px-4 py-1 bg-black/60 w-fit">
          <div class="flex flex-col gap-2  w-fit">
            <div class="text-sm font-semibold text-white text-nowrap w-fit" :class="{ 'text-lg': isSelected }">{{ props.properties.track_name }}</div>
            <div class="text-xs text-gray-300 text-nowrap w-fit" :class="{ 'text-sm': isSelected }">{{ props.properties.artist_name }}</div>
          </div>
        </div>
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
