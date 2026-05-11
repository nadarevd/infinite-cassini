<template>
  <div class="space-y-4">
    <BaseModule padding="p-0" surface-class="bg-meadow-canvas" border-class="border-meadow-lineStrong" :overflow-hidden="true">
      <div class="flex items-center justify-between border-b border-meadow-line px-4 py-2.5 font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">
        <span>Public Identity</span>
        <span>{{ accountLabel }}</span>
      </div>

      <div class="space-y-4 px-4 py-4 sm:px-5 sm:py-5">
        <label class="block space-y-2">
          <span class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">Display name</span>
          <input
            :value="displayName"
            class="h-12 w-full border border-meadow-line bg-meadow-panel px-3 text-[14px] text-meadow-text outline-none transition focus:border-meadow-lineStrong"
            type="text"
            maxlength="48"
            autocomplete="nickname"
            placeholder="How Sound Seed should show you"
            @input="$emit('update:displayName', ($event.target as HTMLInputElement).value)"
          />
        </label>

        <label class="block space-y-2">
          <span class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">Handle</span>
          <div class="flex h-12 items-center border border-meadow-line bg-meadow-panel transition focus-within:border-meadow-lineStrong">
            <span class="px-3 font-mono text-[14px] text-meadow-text3">@</span>
            <input
              :value="handle"
              class="h-full w-full bg-transparent pr-3 text-[14px] text-meadow-text outline-none placeholder:text-meadow-text3"
              type="text"
              maxlength="32"
              autocomplete="username"
              placeholder="your-handle"
              @input="$emit('update:handle', ($event.target as HTMLInputElement).value)"
            />
          </div>
          <p class="text-[12px] leading-5 text-meadow-text2">Your public link will look like <span class="font-mono text-meadow-text">soundseed / {{ normalizedHandle }}</span></p>
        </label>
      </div>
    </BaseModule>

    <BaseModule padding="p-4 sm:p-5" surface-class="bg-meadow-panel2" border-class="border-meadow-line">
      <p class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">Preview</p>

      <div class="mt-4 flex items-center gap-4 border border-meadow-line bg-meadow-canvas p-4">
        <div class="flex h-14 w-14 items-center justify-center border border-meadow-lineStrong bg-meadow-panel font-mono text-[18px] font-semibold uppercase tracking-[0.04em] text-meadow-text">
          {{ initials }}
        </div>

        <div class="min-w-0 flex-1">
          <p class="truncate font-mono text-[24px] font-semibold tracking-[-0.05em] text-meadow-text">{{ displayNamePreview }}</p>
          <p class="truncate text-[13px] text-meadow-text2">@{{ normalizedHandle }}</p>
        </div>
      </div>
    </BaseModule>
  </div>
</template>

<script setup lang="ts">
import { computed } from 'vue';
import BaseModule from '@/components/base/BaseModule.vue';

const props = defineProps<{
  displayName: string;
  handle: string;
  normalizedHandle: string;
  accountLabel: string;
}>();

defineEmits<{
  (event: 'update:displayName', value: string): void;
  (event: 'update:handle', value: string): void;
}>();

const displayNamePreview = computed(() => props.displayName.trim() || 'Sound Seed Explorer');
const initials = computed(() => displayNamePreview.value
  .split(' ')
  .filter(Boolean)
  .slice(0, 2)
  .map(part => part[0]?.toUpperCase())
  .join('') || 'SS');
</script>