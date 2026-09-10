<template>
  <section class="space-y-4">
    <BaseHeader title="HISTORY" />
    <BaseModule padding="p-0" overflow-hidden>
      <button
        v-for="item in items"
        :key="item.key"
        type="button"
        class="flex w-full items-center justify-between border-b border-ss-hairline px-4 py-3 text-left transition last:border-b-0 hover:bg-white/[0.03]"
        @click="emit('select', item.key)"
      >
        <div>
          <div class="text-[14px] font-medium text-white">{{ item.label }}</div>
          <div class="mt-0.5 text-[11px] uppercase tracking-[0.14em] text-ss-text3">{{ item.summary }}</div>
        </div>
        <ion-icon :icon="chevronForward" class="text-[18px] text-ss-text3" />
      </button>
    </BaseModule>
  </section>
</template>

<script setup lang="ts">
import { IonIcon } from '@ionic/vue';
import { chevronForward } from 'ionicons/icons';
import BaseHeader from '@/components/base/BaseHeader.vue';
import BaseModule from '@/components/base/BaseModule.vue';

defineProps<{
  items: Array<{
    key: 'today' | 'yesterday' | 'past-7-days' | 'past-month' | 'archive';
    label: string;
    summary: string;
  }>;
}>();

const emit = defineEmits<{
  (e: 'select', range: 'today' | 'yesterday' | 'past-7-days' | 'past-month' | 'archive'): void;
}>();
</script>
