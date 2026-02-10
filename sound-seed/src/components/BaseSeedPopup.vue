<template>
  <div class="font-sans bg-black/60 shadow-lg rounded-2xl text-white p-2">
    <div class="w-full aspect-square rounded-2xl overflow-hidden">
      <img class="w-24 h-24 object-cover block" :src="albumArtUrl" :alt="props.trackName" />
    </div>
    <!-- <div class="mb-0">
      <h3 class="text-base font-semibold mb-1 leading-snug">{{ props.trackName }}</h3>
      <p class="text-sm ">{{ props.artistName }}</p>
      <p v-if="props.message" class="text-[13px] text-zinc-500 italic pt-2 border-t border-zinc-200">
        {{ props.message }}
      </p>
    </div> -->
  </div>
</template>

<script setup lang="ts">
import { onMounted } from 'vue';

interface Props {
  trackName: string;
  artistName: string;
  albumArtUrl?: string;
  message?: string;
  seedId?: string;
}

const props = defineProps<Props>();

const emit = defineEmits<{
  collect: [seedId: string | undefined];
}>();

onMounted(() => {
  console.log('BaseSeedPopup mounted with props:', props);
});

</script>
