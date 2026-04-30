<template>
  <section class="space-y-4">
    <BaseHeader title="PICKED UP" />

    <BaseModule padding="p-0" overflow-hidden>
      <img
        :src="imageUrl"
        alt="Pickup location preview"
        class="h-auto w-full object-cover"
        loading="lazy"
      />
    </BaseModule>
  </section>
</template>

<script setup lang="ts">
import BaseHeader from '../base/BaseHeader.vue';
import BaseModule from '../base/BaseModule.vue';

defineProps<{
  imageUrl: string;
}>();
</script>