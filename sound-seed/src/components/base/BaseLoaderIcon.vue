<template>
  <div class="inline-flex items-center justify-center" :style="wrapperStyle" role="status" aria-live="polite" :aria-label="label">
    <svg
      xmlns="http://www.w3.org/2000/svg"
      viewBox="0 0 56 56"
      class="h-full w-full"
      role="img"
      :aria-label="label"
    >
      <title>Vortex</title>
      <desc>Outer ring sweeps clockwise while the inner ring counter-rotates.</desc>
      <defs>
        <circle id="base-dot" r="2.4" fill="#ffffff" opacity="0.07" />
        <circle id="lit-dot" r="3.1" />
      </defs>

      <use href="#base-dot" x="6" y="6" /><use href="#base-dot" x="17" y="6" /><use href="#base-dot" x="28" y="6" /><use href="#base-dot" x="39" y="6" /><use href="#base-dot" x="50" y="6" />
      <use href="#base-dot" x="6" y="17" /><use href="#base-dot" x="17" y="17" /><use href="#base-dot" x="28" y="17" /><use href="#base-dot" x="39" y="17" /><use href="#base-dot" x="50" y="17" />
      <use href="#base-dot" x="6" y="28" /><use href="#base-dot" x="17" y="28" /><use href="#base-dot" x="28" y="28" /><use href="#base-dot" x="39" y="28" /><use href="#base-dot" x="50" y="28" />
      <use href="#base-dot" x="6" y="39" /><use href="#base-dot" x="17" y="39" /><use href="#base-dot" x="28" y="39" /><use href="#base-dot" x="39" y="39" /><use href="#base-dot" x="50" y="39" />
      <use href="#base-dot" x="6" y="50" /><use href="#base-dot" x="17" y="50" /><use href="#base-dot" x="28" y="50" /><use href="#base-dot" x="39" y="50" /><use href="#base-dot" x="50" y="50" />

      <use class="loader-lit d00" href="#lit-dot" x="6" y="6" /><use class="loader-lit d01" href="#lit-dot" x="17" y="6" /><use class="loader-lit d02" href="#lit-dot" x="28" y="6" /><use class="loader-lit d03" href="#lit-dot" x="39" y="6" /><use class="loader-lit d04" href="#lit-dot" x="50" y="6" />
      <use class="loader-lit d10" href="#lit-dot" x="6" y="17" /><use class="loader-lit d11" href="#lit-dot" x="17" y="17" /><use class="loader-lit d12" href="#lit-dot" x="28" y="17" /><use class="loader-lit d13" href="#lit-dot" x="39" y="17" /><use class="loader-lit d14" href="#lit-dot" x="50" y="17" />
      <use class="loader-lit d20" href="#lit-dot" x="6" y="28" /><use class="loader-lit d21" href="#lit-dot" x="17" y="28" /><use class="loader-lit d22" href="#lit-dot" x="28" y="28" /><use class="loader-lit d23" href="#lit-dot" x="39" y="28" /><use class="loader-lit d24" href="#lit-dot" x="50" y="28" />
      <use class="loader-lit d30" href="#lit-dot" x="6" y="39" /><use class="loader-lit d31" href="#lit-dot" x="17" y="39" /><use class="loader-lit d32" href="#lit-dot" x="28" y="39" /><use class="loader-lit d33" href="#lit-dot" x="39" y="39" /><use class="loader-lit d34" href="#lit-dot" x="50" y="39" />
      <use class="loader-lit d40" href="#lit-dot" x="6" y="50" /><use class="loader-lit d41" href="#lit-dot" x="17" y="50" /><use class="loader-lit d42" href="#lit-dot" x="28" y="50" /><use class="loader-lit d43" href="#lit-dot" x="39" y="50" /><use class="loader-lit d44" href="#lit-dot" x="50" y="50" />
    </svg>
  </div>
</template>

<script setup lang="ts">
import { computed } from 'vue';

const props = withDefaults(defineProps<{
  size?: number;
  label?: string;
}>(), {
  size: 56,
  label: 'Loading',
});

const wrapperStyle = computed(() => ({
  width: `${props.size}px`,
  height: `${props.size}px`,
}));
</script>

<style scoped>
.loader-lit {
  fill: #ffffff;
  opacity: 0;
  animation: icon-51-k 2400ms linear infinite both;
}

@keyframes icon-51-k {
  0% {
    opacity: 0;
  }

  4% {
    opacity: 1;
  }

  26% {
    opacity: 0.08;
  }

  100% {
    opacity: 0;
  }
}

@media (prefers-reduced-motion: reduce) {
  .loader-lit {
    animation: none;
    opacity: 0.45;
  }
}

.d00,
.d11,
.d22 {
  animation-delay: 0ms;
}

.d01 {
  animation-delay: 150ms;
}

.d02,
.d21 {
  animation-delay: 300ms;
}

.d03 {
  animation-delay: 450ms;
}

.d04,
.d31 {
  animation-delay: 600ms;
}

.d10 {
  animation-delay: 2250ms;
}

.d12,
.d20 {
  animation-delay: 2100ms;
}

.d13,
.d40 {
  animation-delay: 1800ms;
}

.d14 {
  animation-delay: 750ms;
}

.d23,
.d42 {
  animation-delay: 1500ms;
}

.d24,
.d32 {
  animation-delay: 900ms;
}

.d30 {
  animation-delay: 1950ms;
}

.d33,
.d44 {
  animation-delay: 1200ms;
}

.d34 {
  animation-delay: 1050ms;
}

.d41 {
  animation-delay: 1650ms;
}

.d43 {
  animation-delay: 1350ms;
}
</style>
