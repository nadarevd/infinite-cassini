<template>
  <div>
    <Analytics />
    <ion-app>
      <div class="box-border flex min-h-dvh w-full justify-center min-[835px]:px-6">
        <div class="relative min-h-dvh w-full max-w-[834px] overflow-hidden">
          <ion-router-outlet />
        </div>
      </div>
    </ion-app>
  </div>
</template>

<script setup lang="ts">
import { IonApp, IonRouterOutlet } from '@ionic/vue';
import { Analytics } from '@vercel/analytics/vue';
</script>

<style scoped>
:global(html),
:global(body),
:global(#app) {
  min-height: 100%;
}

:global(body) {
  margin: 0;
}
</style>
