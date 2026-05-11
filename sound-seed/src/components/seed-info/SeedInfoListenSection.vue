<template>
  <section class="space-y-3">
    <BaseHeader title="WHERE TO LISTEN" />

    <BaseModule
      padding="p-0"
      surface-class="bg-meadow-canvas"
      border-class="border-meadow-lineStrong"
      overflow-hidden
      corner-accent
    >
      <a
        v-for="link in links"
        :key="link.key"
        :href="link.href"
        target="_blank"
        rel="noopener noreferrer"
        class="flex items-center gap-3 border-b border-meadow-line px-3 py-3 transition-colors duration-150 last:border-b-0 hover:bg-white/[0.02]"
      >
        <span class="flex h-7 w-7 flex-none items-center justify-center border border-meadow-line" :class="tileClass(link.platform)">
          <svg
            v-if="link.platform === 'youtube'"
            viewBox="0 0 40 40"
            class="h-5 w-5"
            aria-hidden="true"
          >
            <rect width="40" height="40" rx="10" fill="#FF2323" />
            <path d="M27.8 20.1 16.6 26.5V13.7l11.2 6.4Z" fill="#fff" />
          </svg>

          <svg
            v-else
            viewBox="0 0 40 40"
            class="h-5 w-5"
            aria-hidden="true"
          >
            <rect width="40" height="40" rx="10" fill="#FF7A00" />
            <path d="M11 25.6h2.1v-7.1H11v7.1Zm3.1 0h2.1v-9.1h-2.1v9.1Zm3.1 0h2.1V15h-2.1v10.6Zm3.1 0h2.1V13.8h-2.1v11.8Zm3.1 0h7.4a4.2 4.2 0 0 0 .2-8.4 6.2 6.2 0 0 0-12 1.9v6.5Z" fill="#fff" />
          </svg>
        </span>

        <span class="min-w-0 flex-1">
          <span class="block font-mono text-[9px] uppercase tracking-[0.18em] text-meadow-text3">
            {{ link.platform }}
          </span>
          <span class="block text-[13px] font-medium text-ss-text">
            {{ link.label }}
          </span>
          <span v-if="link.subtitle" class="mt-0.5 block text-[12px] text-ss-text3">
            {{ link.subtitle }}
          </span>
        </span>

        <ion-icon :icon="chevronForward" class="text-[13px] text-meadow-text3"></ion-icon>
      </a>
    </BaseModule>
  </section>
</template>

<script setup lang="ts">
import { IonIcon } from '@ionic/vue';
import { chevronForward } from 'ionicons/icons';
import BaseHeader from '../base/BaseHeader.vue';
import BaseModule from '../base/BaseModule.vue';

type Platform = 'youtube' | 'soundcloud';

defineProps<{
  links: Array<{
    key: string;
    label: string;
    href: string;
    subtitle?: string;
    platform: Platform;
  }>;
}>();

const tileClass = (platform: Platform) => {
  if (platform === 'youtube') return 'bg-[#FF2323]/10';
  return 'bg-[#FF7A00]/10';
};
</script>