<template>
  <section class="space-y-3">
    <BaseHeader title="PICKED UP" />

    <BaseModule
      padding="p-0"
      surface-class="bg-meadow-canvas"
      border-class="border-meadow-lineStrong"
      overflow-hidden
      corner-accent
    >
      <div class="flex items-center justify-between border-b border-meadow-line px-3 py-2 font-mono text-[10px] uppercase tracking-[0.16em] text-meadow-text3">
        <span>Pickup Zone</span>
        <span>Snapshot</span>
      </div>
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