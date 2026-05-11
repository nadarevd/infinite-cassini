<template>
  <div class="space-y-4">
    <BaseModule padding="p-4 sm:p-5" surface-class="bg-meadow-canvas" border-class="border-meadow-lineStrong">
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
      <p class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">Birthday</p>
      <p class="mt-2 text-[13px] leading-5 text-meadow-text2">Use the split controls instead of the native date picker so the step stays predictable across devices.</p>

      <div class="mt-4 grid gap-3 sm:grid-cols-[minmax(0,1.3fr)_minmax(0,0.8fr)_minmax(0,1fr)]">
        <label class="block space-y-2">
          <span class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">Month</span>
          <select
            :value="monthValue"
            class="h-12 w-full border border-meadow-line bg-meadow-panel px-3 text-[14px] text-meadow-text outline-none transition focus:border-meadow-lineStrong"
            @change="updateBirthdate({ month: Number(($event.target as HTMLSelectElement).value) || null })"
          >
            <option value="">Month</option>
            <option v-for="month in monthOptions" :key="month.value" :value="month.value">{{ month.label }}</option>
          </select>
        </label>

        <label class="block space-y-2">
          <span class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">Day</span>
          <select
            :value="dayValue"
            class="h-12 w-full border border-meadow-line bg-meadow-panel px-3 text-[14px] text-meadow-text outline-none transition focus:border-meadow-lineStrong"
            @change="updateBirthdate({ day: Number(($event.target as HTMLSelectElement).value) || null })"
          >
            <option value="">Day</option>
            <option v-for="day in dayOptions" :key="day" :value="day">{{ day }}</option>
          </select>
        </label>

        <label class="block space-y-2">
          <span class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">Year</span>
          <select
            :value="yearValue"
            class="h-12 w-full border border-meadow-line bg-meadow-panel px-3 text-[14px] text-meadow-text outline-none transition focus:border-meadow-lineStrong"
            @change="updateBirthdate({ year: Number(($event.target as HTMLSelectElement).value) || null })"
          >
            <option value="">Year</option>
            <option v-for="year in yearOptions" :key="year" :value="year">{{ year }}</option>
          </select>
        </label>
      </div>
    </BaseModule>

    <BaseModule padding="p-4 sm:p-5" surface-class="bg-meadow-canvas" border-class="border-meadow-lineStrong">
      <p class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">Public description</p>

      <div class="mt-4 space-y-4">
        <label class="block space-y-2">
          <span class="font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">Status line</span>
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
import { computed } from 'vue';
import BaseModule from '@/components/base/BaseModule.vue';

type BirthdatePatch = {
  year?: number | null;
  month?: number | null;
  day?: number | null;
};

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

const parseBirthdate = (value: string) => {
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(value || '');
  if (!match) {
    return {
      year: null,
      month: null,
      day: null,
    };
  }

  return {
    year: Number(match[1]),
    month: Number(match[2]),
    day: Number(match[3]),
  };
};

const yearOptions = Array.from({ length: 100 }, (_, index) => new Date().getFullYear() - 13 - index);

const birthParts = computed(() => parseBirthdate(props.birthdate));
const yearValue = computed(() => birthParts.value.year ?? '');
const monthValue = computed(() => birthParts.value.month ?? '');
const dayValue = computed(() => birthParts.value.day ?? '');

const dayOptions = computed(() => {
  if (!birthParts.value.month) {
    return Array.from({ length: 31 }, (_, index) => index + 1);
  }

  const year = birthParts.value.year || 2000;
  const totalDays = new Date(year, birthParts.value.month, 0).getDate();
  return Array.from({ length: totalDays }, (_, index) => index + 1);
});

const toIsoDate = (year: number, month: number, day: number) => {
  const nextMonth = String(month).padStart(2, '0');
  const nextDay = String(day).padStart(2, '0');
  return `${year}-${nextMonth}-${nextDay}`;
};

const updateBirthdate = (patch: BirthdatePatch) => {
  const nextYear = patch.year === undefined ? birthParts.value.year : patch.year;
  const nextMonth = patch.month === undefined ? birthParts.value.month : patch.month;
  const nextDay = patch.day === undefined ? birthParts.value.day : patch.day;

  if (!nextYear || !nextMonth || !nextDay) {
    emit('update:birthdate', '');
    return;
  }

  const maxDays = new Date(nextYear, nextMonth, 0).getDate();
  const safeDay = Math.min(nextDay, maxDays);
  emit('update:birthdate', toIsoDate(nextYear, nextMonth, safeDay));
};
</script>