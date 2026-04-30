<template>
  <section class="space-y-4">
    <BaseHeader title="DETAILS" />

    <BaseModule>
      <div class="flex items-start gap-4">
        <div class="h-28 w-28 flex-none overflow-hidden border border-white/5 bg-white/[0.03]">
          <img
            v-if="albumArtUrl"
            :src="albumArtUrl"
            :alt="`${trackName} cover art`"
            class="h-full w-full object-cover"
          />
        </div>

        <div class="min-w-0 flex-1">
          <h3 class="break-words text-[25px] font-semibold leading-[0.95] tracking-[-0.09em] text-ss-text">
            {{ trackName }}
          </h3>

          <p
            v-if="releaseName"
            class="mt-2 break-words text-[14px] leading-tight text-ss-text2"
          >
            {{ releaseName }}
          </p>

          <div class="mt-4 flex items-center gap-3">
            <div class="flex h-[30px] w-[30px] items-center justify-center overflow-hidden rounded-full border border-white/5 bg-white/[0.06] text-[12px] font-medium uppercase text-ss-text2">
              <img
                v-if="albumArtUrl"
                :src="albumArtUrl"
                :alt="artistName"
                class="h-full w-full object-cover"
              />
              <span v-else>{{ artistInitial }}</span>
            </div>
            <p class="min-w-0 truncate text-[14px] font-semibold text-ss-text">
              {{ artistName }}
            </p>
          </div>
        </div>
      </div>
    </BaseModule>
  </section>
</template>

<script setup lang="ts">
import { computed } from 'vue';
import BaseHeader from '../base/BaseHeader.vue';
import BaseModule from '../base/BaseModule.vue';

const props = defineProps<{
  trackName: string;
  artistName: string;
  albumArtUrl?: string;
  releaseName?: string | null;
}>();

const artistInitial = computed(() => props.artistName.trim().charAt(0) || '?');
</script>