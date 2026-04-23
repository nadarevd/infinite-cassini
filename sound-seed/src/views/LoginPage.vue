<template>
  <ion-page>
    <ion-content :fullscreen="true" :scroll-y="false">
      <div class="login-layout">
        <!-- Top section -->
        <div class="flex-1 flex flex-col items-center justify-center px-8">
          <div class="w-16 h-16 rounded-2xl bg-ss-green/10 flex items-center justify-center mb-6">
            <ion-icon :icon="musicalNotes" class="text-ss-green text-3xl"></ion-icon>
          </div>
          <h1 class="text-3xl font-extrabold text-white tracking-tight mb-2">SoundSeed</h1>
          <p class="text-ss-text2 text-center text-sm leading-relaxed max-w-[260px]">
            Discover music left by real people in real places. Walk the city, collect songs.
          </p>
        </div>

        <!-- Bottom section -->
        <div class="px-6 pb-12">
          <button @click="handleLogin" class="w-full flex items-center justify-center gap-3 bg-ss-green text-black font-bold text-base py-4 rounded-ss active:scale-[0.98] transition-transform">
            <ion-icon :icon="logoSpotify" class="text-xl"></ion-icon>
            Continue with Spotify
          </button>
          <p v-if="error" class="text-red-400 text-center text-sm mt-4">{{ error }}</p>
          <p class="text-ss-text3 text-center text-xs mt-4">By continuing, you agree to our Terms & Privacy Policy.</p>
        </div>
      </div>
    </ion-content>
  </ion-page>
</template>

<script setup lang="ts">
import { IonPage, IonContent, IonIcon } from '@ionic/vue';
import { musicalNotes, logoSpotify } from 'ionicons/icons';
import { useAuthStore } from '@/stores/auth';
import { ref } from 'vue';

const authStore = useAuthStore();
const error = ref('');

const handleLogin = async () => {
  try {
    await authStore.signInWithSpotify();
  } catch (e: any) {
    error.value = e.message;
  }
};
</script>

<style scoped>
.login-layout {
  position: absolute;
  inset: 0;
  display: flex;
  flex-direction: column;
  background: var(--ss-bg);
}
</style>
