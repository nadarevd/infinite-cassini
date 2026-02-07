<template>
  <ion-page>
    <ion-content :fullscreen="true" class="ion-padding">
      <div class="login-container">
        <h1>SoundSeed</h1>
        <p>Discover music in the real world.</p>
        
        <ion-button expand="block" color="success" @click="handleLogin">
          <ion-icon slot="start" :icon="musicalNotes"></ion-icon>
          Sign in with Spotify
        </ion-button>
        
        <p v-if="error" class="error-message">{{ error }}</p>
      </div>
    </ion-content>
  </ion-page>
</template>

<script setup lang="ts">
import { IonPage, IonContent, IonButton, IonIcon } from '@ionic/vue';
import { musicalNotes } from 'ionicons/icons';
import { useAuthStore } from '@/stores/auth';
import { ref } from 'vue';
import { useRouter } from 'vue-router';

const authStore = useAuthStore();
const router = useRouter();
const error = ref('');

const handleLogin = async () => {
  try {
    await authStore.signInWithSpotify();
    // Redirect is handled by Supabase OAuth
  } catch (e: any) {
    error.value = e.message;
  }
};
</script>

<style scoped>
.login-container {
  display: flex;
  flex-direction: column;
  justify-content: center;
  align-items: center;
  height: 100%;
  text-align: center;
}

h1 {
  font-size: 2.5rem;
  font-weight: bold;
  margin-bottom: 0.5rem;
}

.error-message {
  color: var(--ion-color-danger);
  margin-top: 1rem;
}
</style>
