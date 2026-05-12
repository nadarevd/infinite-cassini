<template>
  <div class="space-y-4">
    <BaseModule padding="p-4 sm:p-5" surface-class="bg-meadow-panel2" border-class="border-meadow-lineStrong">
      <p class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">Account details</p>

      <div class="mt-4 grid gap-4 sm:grid-cols-2">
        <label class="block space-y-2">
          <span class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">First name</span>
          <input
            :value="firstName"
            class="h-12 w-full border border-meadow-line bg-meadow-panel px-3 text-[14px] text-meadow-text outline-none transition focus:border-meadow-lineStrong"
            type="text"
            autocomplete="given-name"
            placeholder="First name"
            @input="$emit('update:firstName', ($event.target as HTMLInputElement).value)"
          />
        </label>

        <label class="block space-y-2">
          <span class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">Last name</span>
          <input
            :value="lastName"
            class="h-12 w-full border border-meadow-line bg-meadow-panel px-3 text-[14px] text-meadow-text outline-none transition focus:border-meadow-lineStrong"
            type="text"
            autocomplete="family-name"
            placeholder="Last name"
            @input="$emit('update:lastName', ($event.target as HTMLInputElement).value)"
          />
        </label> 
      </div>
    </BaseModule>

    <BaseModule padding="p-4 sm:p-5" surface-class="bg-meadow-panel2" border-class="border-meadow-line">
      <p class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">Birthday <span class="text-red-400 text-lg relative mt-2">*</span></p>

      <!-- Drum-roll wheel picker -->
      <div class="relative mt-4 select-none overflow-hidden" style="height: 220px;">
        <!-- Center selection stripe (sits above the masked columns) -->
        <div
          class="pointer-events-none absolute inset-x-0 z-10"
          style="top: 88px; height: 44px; background: rgba(255,255,255,0.055); border-top: 1px solid rgba(255,255,255,0.09); border-bottom: 1px solid rgba(255,255,255,0.09);"
        ></div>

        <!-- Scrollable columns — fade applied via mask so the stripe stays crisp -->
        <div
          class="absolute inset-0 flex"
          style="-webkit-mask-image: linear-gradient(to bottom, transparent 0%, black 30%, black 70%, transparent 100%); mask-image: linear-gradient(to bottom, transparent 0%, black 30%, black 70%, transparent 100%);"
        >
          <!-- Month -->
          <div
            ref="monthEl"
            class="wheel-col flex-[1.6] snap-y snap-mandatory overflow-y-scroll"
            @scroll.passive="onMonthScroll"
          >
            <div class="h-[88px] shrink-0"></div>
            <div
              v-for="m in monthOptions"
              :key="m.value"
              class="flex h-[44px] shrink-0 snap-center items-center justify-center text-[16px] text-meadow-text"
            >{{ m.label }}</div>
            <div class="h-[88px] shrink-0"></div>
          </div>

          <!-- Day -->
          <div
            ref="dayEl"
            class="wheel-col flex-1 snap-y snap-mandatory overflow-y-scroll"
            @scroll.passive="onDayScroll"
          >
            <div class="h-[88px] shrink-0"></div>
            <div
              v-for="d in dayOptions"
              :key="d"
              class="flex h-[44px] shrink-0 snap-center items-center justify-center text-[16px] text-meadow-text"
            >{{ d }}</div>
            <div class="h-[88px] shrink-0"></div>
          </div>

          <!-- Year -->
          <div
            ref="yearEl"
            class="wheel-col flex-[1.2] snap-y snap-mandatory overflow-y-scroll"
            @scroll.passive="onYearScroll"
          >
            <div class="h-[88px] shrink-0"></div>
            <div
              v-for="y in yearOptions"
              :key="y"
              class="flex h-[44px] shrink-0 snap-center items-center justify-center text-[16px] text-meadow-text"
            >{{ y }}</div>
            <div class="h-[88px] shrink-0"></div>
          </div>
        </div>
      </div>
    </BaseModule>

    <BaseModule padding="p-4 sm:p-5" surface-class="bg-meadow-panel2" border-class="border-meadow-lineStrong">
      <p class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">Public description</p>

      <div class="mt-4 space-y-4">
        <label class="block space-y-2">
          <span class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">Status</span>
          <input
            :value="statusText"
            class="h-12 w-full border border-meadow-line bg-meadow-panel px-3 text-[14px] text-meadow-text outline-none transition focus:border-meadow-lineStrong"
            type="text"
            maxlength="80"
            placeholder="A short line for your profile"
            @input="$emit('update:statusText', ($event.target as HTMLInputElement).value)"
          />
        </label>

        <label class="block space-y-2">
          <span class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">Bio</span>
          <textarea
            :value="bio"
            class="min-h-[148px] w-full border border-meadow-line bg-meadow-panel px-3 py-3 text-[14px] leading-6 text-meadow-text outline-none transition focus:border-meadow-lineStrong"
            rows="5"
            maxlength="280"
            placeholder="Tell people what you plant, what you chase, or the mood your profile carries."
            @input="$emit('update:bio', ($event.target as HTMLTextAreaElement).value)"
          />
        </label>
      </div>
    </BaseModule>
  </div>
</template>

<script setup lang="ts">
import { computed, nextTick, onMounted, ref, watch } from 'vue';
import BaseModule from '@/components/base/BaseModule.vue';

const ITEM_H = 44;
const DEFAULT_YEAR = new Date().getFullYear() - 25;

const props = defineProps<{
  firstName: string;
  lastName: string;
  birthdate: string;
  statusText: string;
  bio: string;
}>();

const emit = defineEmits<{
  (event: 'update:firstName', value: string): void;
  (event: 'update:lastName', value: string): void;
  (event: 'update:birthdate', value: string): void;
  (event: 'update:statusText', value: string): void;
  (event: 'update:bio', value: string): void;
}>();

const monthOptions = [
  { value: 1, label: 'January' },
  { value: 2, label: 'February' },
  { value: 3, label: 'March' },
  { value: 4, label: 'April' },
  { value: 5, label: 'May' },
  { value: 6, label: 'June' },
  { value: 7, label: 'July' },
  { value: 8, label: 'August' },
  { value: 9, label: 'September' },
  { value: 10, label: 'October' },
  { value: 11, label: 'November' },
  { value: 12, label: 'December' },
];

const yearOptions = Array.from({ length: 100 }, (_, i) => new Date().getFullYear() - 13 - i);

// --- Wheel DOM refs ---
const monthEl = ref<HTMLElement | null>(null);
const dayEl = ref<HTMLElement | null>(null);
const yearEl = ref<HTMLElement | null>(null);

// --- Local selected values, initialized from the prop ---
const parsedInit = /^(\d{4})-(\d{2})-(\d{2})$/.exec(props.birthdate || '');
const localYear  = ref<number>(parsedInit ? Number(parsedInit[1]) : DEFAULT_YEAR);
const localMonth = ref<number>(parsedInit ? Number(parsedInit[2]) : 1);
const localDay   = ref<number>(parsedInit ? Number(parsedInit[3]) : 1);

// Day options react to the selected month + year
const dayOptions = computed(() => {
  const total = new Date(localYear.value, localMonth.value, 0).getDate();
  return Array.from({ length: total }, (_, i) => i + 1);
});

// --- Helpers ---
const toIsoDate = (y: number, m: number, d: number) =>
  `${y}-${String(m).padStart(2, '0')}-${String(d).padStart(2, '0')}`;

function scrollToIndex(el: HTMLElement | null, index: number, smooth = false) {
  if (!el || index < 0) return;
  if (smooth) {
    el.scrollTo({ top: index * ITEM_H, behavior: 'smooth' });
  } else {
    el.scrollTop = index * ITEM_H;
  }
}

// --- Scroll handlers ---
function onMonthScroll(e: Event) {
  const el = e.target as HTMLElement;
  const index = Math.min(Math.round(el.scrollTop / ITEM_H), monthOptions.length - 1);
  localMonth.value = monthOptions[index].value;
}

function onDayScroll(e: Event) {
  const el = e.target as HTMLElement;
  const index = Math.min(Math.round(el.scrollTop / ITEM_H), dayOptions.value.length - 1);
  localDay.value = dayOptions.value[index];
}

function onYearScroll(e: Event) {
  const el = e.target as HTMLElement;
  const index = Math.min(Math.round(el.scrollTop / ITEM_H), yearOptions.length - 1);
  localYear.value = yearOptions[index];
}

// Clamp day when month/year change shrinks the day list
watch(dayOptions, (newOptions) => {
  if (localDay.value > newOptions.length) {
    localDay.value = newOptions.length;
    nextTick(() => scrollToIndex(dayEl.value, newOptions.length - 1, true));
  }
});

// Emit combined birthdate whenever any wheel value changes
watch([localYear, localMonth, localDay], ([y, m, d]) => {
  emit('update:birthdate', toIsoDate(y, m, d));
}, { immediate: true });

// Set initial wheel scroll positions after mount
onMounted(() => {
  nextTick(() => {
    scrollToIndex(monthEl.value, localMonth.value - 1);
    scrollToIndex(dayEl.value, localDay.value - 1);
    const yIdx = yearOptions.indexOf(localYear.value);
    scrollToIndex(yearEl.value, yIdx >= 0 ? yIdx : 0);
  });
});
</script>

<style scoped>
.wheel-col::-webkit-scrollbar { display: none; }
.wheel-col { -ms-overflow-style: none; scrollbar-width: none; }
</style>