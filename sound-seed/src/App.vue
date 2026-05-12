<template>
  <div>
    <Analytics/>
    <ion-app>
      <ion-router-outlet />
    </ion-app>
  </div>
</template>

<script setup lang="ts">
import { IonApp, IonRouterOutlet } from '@ionic/vue';
import { Analytics } from "@vercel/analytics/vue"
</script>
