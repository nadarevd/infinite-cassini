<template>
  <section class="space-y-4">
    <BaseHeader title="WHERE TO LISTEN" />

    <BaseModule padding="p-0" overflow-hidden>
      <a
        v-for="link in links"
        :key="link.key"
        :href="link.href"
        target="_blank"
        rel="noopener noreferrer"
        class="flex items-center gap-4 border-b border-ss-hairline px-4 py-4 transition-colors duration-150 last:border-b-0 hover:bg-white/[0.02]"
      >
        <span class="flex h-7 w-7 flex-none items-center justify-center rounded-[14px]" :class="tileClass(link.platform)">
          <svg
            v-if="link.platform === 'spotify'"
            viewBox="0 0 40 40"
            class="h-6 w-6"
            aria-hidden="true"
          >
            <circle cx="20" cy="20" r="20" fill="#1ED760" />
            <path d="M11.4 15.7c5.6-1.7 12-1.2 17.8 1.4" stroke="#fff" stroke-linecap="round" stroke-width="2.8" />
            <path d="M12.9 20.5c4.8-1.3 9.9-.9 14.5 1.1" stroke="#fff" stroke-linecap="round" stroke-width="2.4" />
            <path d="M14.7 25.1c3.5-.9 7.3-.6 10.6.8" stroke="#fff" stroke-linecap="round" stroke-width="2.1" />
          </svg>

          <svg
            v-else-if="link.platform === 'youtube'"
            viewBox="0 0 40 40"
            class="h-6 w-6"
            aria-hidden="true"
          >
            <rect width="40" height="40" rx="10" fill="#FF2323" />
            <path d="M27.8 20.1 16.6 26.5V13.7l11.2 6.4Z" fill="#fff" />
          </svg>

          <svg
            v-else
            viewBox="0 0 40 40"
            class="h-6 w-6"
            aria-hidden="true"
          >
            <rect width="40" height="40" rx="10" fill="#FF7A00" />
            <path d="M11 25.6h2.1v-7.1H11v7.1Zm3.1 0h2.1v-9.1h-2.1v9.1Zm3.1 0h2.1V15h-2.1v10.6Zm3.1 0h2.1V13.8h-2.1v11.8Zm3.1 0h7.4a4.2 4.2 0 0 0 .2-8.4 6.2 6.2 0 0 0-12 1.9v6.5Z" fill="#fff" />
          </svg>
        </span>

        <span class="min-w-0 flex-1">
          <span class="block text-sm font-medium text-ss-text">
            {{ link.label }}
          </span>
          <span v-if="link.subtitle" class="mt-1 block text-sm text-ss-text3">
            {{ link.subtitle }}
          </span>
        </span>

        <ion-icon :icon="chevronForward" class="text-sm text-[#1B9BFF]"></ion-icon>
      </a>
    </BaseModule>
  </section>
</template>

<script setup lang="ts">
import { IonIcon } from '@ionic/vue';
import { chevronForward } from 'ionicons/icons';
import BaseHeader from '../base/BaseHeader.vue';
import BaseModule from '../base/BaseModule.vue';

type Platform = 'spotify' | 'youtube' | 'soundcloud';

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
  if (platform === 'spotify') return 'bg-[#1ED760]/10';
  if (platform === 'youtube') return 'bg-[#FF2323]/10';
  return 'bg-[#FF7A00]/10';
};
</script>