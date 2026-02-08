<template>
  <div class="seed-popup">
    <div class="album-art">
      <img :src="albumArtUrl" :alt="props.trackName" />
    </div>
    <div class="seed-info">
      <h3 class="track-name">{{ props.trackName }}</h3>
      <p class="artist-name">{{ props.artistName }}</p>
      <p v-if="props.message" class="message">{{ props.message }}</p>
    </div>
    <div class="actions">
      <button class="collect-btn" @click="handleCollect">
        <ion-icon :icon="addCircleOutline"></ion-icon>
        Collect
      </button>
    </div>
  </div>
</template>

<script setup lang="ts">
import { IonIcon } from '@ionic/vue';
import { addCircleOutline } from 'ionicons/icons';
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

const handleCollect = () => {
  emit('collect', props.seedId);
};
</script>

<style>
.seed-popup {
  min-width: 280px !important;
  max-width: 320px !important;
  font-family: system-ui, -apple-system, sans-serif;
  display: block !important;
  visibility: visible !important;
}

.seed-popup .album-art {
  width: 100%;
  aspect-ratio: 1;
  border-radius: 8px;
  overflow: hidden;
  margin-bottom: 12px;
  box-shadow: 0 4px 12px rgba(0, 0, 0, 0.3);
  background: #f0f0f0;
}

.seed-popup .album-art img {
  width: 100%;
  height: 100%;
  object-fit: cover;
  display: block;
}

.seed-popup .seed-info {
  margin-bottom: 12px;
}

.seed-popup .track-name {
  font-size: 16px !important;
  font-weight: 600 !important;
  color: #1a1a1a !important;
  margin: 0 0 4px 0 !important;
  line-height: 1.3 !important;
  display: block !important;
}

.seed-popup .artist-name {
  font-size: 14px !important;
  color: #666 !important;
  margin: 0 0 8px 0 !important;
  display: block !important;
}

.seed-popup .message {
  font-size: 13px !important;
  color: #888 !important;
  font-style: italic;
  margin: 0 !important;
  padding-top: 8px;
  border-top: 1px solid #eee;
}

.seed-popup .actions {
  display: flex !important;
  gap: 8px;
}

.seed-popup .collect-btn {
  flex: 1;
  display: flex !important;
  align-items: center;
  justify-content: center;
  gap: 6px;
  padding: 10px 16px !important;
  background: linear-gradient(135deg, #1db954 0%, #1ed760 100%) !important;
  color: white !important;
  border: none !important;
  border-radius: 24px !important;
  font-size: 14px !important;
  font-weight: 600 !important;
  cursor: pointer;
  transition: all 0.2s ease;
  box-shadow: 0 2px 8px rgba(29, 185, 84, 0.3);
}

.seed-popup .collect-btn:hover {
  transform: translateY(-1px);
  box-shadow: 0 4px 12px rgba(29, 185, 84, 0.4);
}

.seed-popup .collect-btn:active {
  transform: translateY(0);
}

.seed-popup .collect-btn ion-icon {
  font-size: 20px;
}
</style>
