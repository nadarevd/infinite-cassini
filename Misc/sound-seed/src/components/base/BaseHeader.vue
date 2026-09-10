<template>
  <div class="flex items-center" :style="{ gap }">
    <div v-if="includeIcon">
      <slot name="icon">
        <svg
          viewBox="0 0 56 56"
          class="flex-none"
          :class="iconClass"
          :style="{ width: iconSize, height: iconSize }"
          aria-hidden="true"
        >
          <circle
            v-for="cell in cells"
            :key="`bg-${cell.x}-${cell.y}`"
            :cx="cell.x"
            :cy="cell.y"
            r="2.4"
            class="dot-matrix-bg"
          />
          <circle
            v-for="cell in cells"
            :key="`lit-${cell.x}-${cell.y}`"
            :cx="cell.x"
            :cy="cell.y"
            r="3.1"
            class="dot-matrix-lit"
            :style="{ animationDelay: `${cell.delay}ms` }"
          />
        </svg>
      </slot>
    </div>

    <component
      :is="as"
      class="leading-none"
      :class="titleClass"
      :style="{ fontSize, letterSpacing }"
    >
      {{ title }}
    </component>
  </div>
</template>

<script lang="ts">
import { defineComponent } from 'vue';

const cells = [
  { x: 6, y: 6, delay: 0 },
  { x: 17, y: 6, delay: 2283 },
  { x: 28, y: 6, delay: 1617 },
  { x: 39, y: 6, delay: 1466 },
  { x: 50, y: 6, delay: 31 },
  { x: 6, y: 17, delay: 2106 },
  { x: 17, y: 17, delay: 296 },
  { x: 28, y: 17, delay: 1206 },
  { x: 39, y: 17, delay: 333 },
  { x: 50, y: 17, delay: 2241 },
  { x: 6, y: 28, delay: 1929 },
  { x: 17, y: 28, delay: 967 },
  { x: 28, y: 28, delay: 1238 },
  { x: 39, y: 28, delay: 1004 },
  { x: 50, y: 28, delay: 2252 },
  { x: 6, y: 39, delay: 1955 },
  { x: 17, y: 39, delay: 2517 },
  { x: 28, y: 39, delay: 1139 },
  { x: 39, y: 39, delay: 1076 },
  { x: 50, y: 39, delay: 1362 },
  { x: 6, y: 50, delay: 2132 },
  { x: 17, y: 50, delay: 920 },
  { x: 28, y: 50, delay: 1274 },
  { x: 39, y: 50, delay: 1310 },
  { x: 50, y: 50, delay: 1019 },
];

export default defineComponent({
  name: 'BaseHeader',
  props: {
    title: {
      type: String,
      required: true,
    },
    as: {
      type: String,
      default: 'h2',
    },
    fontSize: {
      type: String,
      default: '14px',
    },
    iconSize: {
      type: String,
      default: '15px',
    },
    gap: {
      type: String,
      default: '0.75rem',
    },
    letterSpacing: {
      type: String,
      default: '0.14em',
    },
    titleClass: {
      type: String,
      default: 'font-mono font-medium uppercase text-meadow-text2',
    },
    iconClass: {
      type: String,
      default: 'text-meadow-text3',
    },
    includeIcon: {
      type: Boolean,
      default: true,
    },
  },
  setup() {
    return { cells };
  },
});
</script>

<style scoped>
.dot-matrix-bg {
  fill: currentColor;
  opacity: 0.14;
}

.dot-matrix-lit {
  fill: currentColor;
  opacity: 0.05;
  animation: dot-matrix-sparkle 2600ms cubic-bezier(0.65, 0, 0.35, 1) infinite both;
}

@keyframes dot-matrix-sparkle {
  0% {
    opacity: 0.05;
  }

  40% {
    opacity: 0.05;
  }

  50% {
    opacity: 1;
  }

  60% {
    opacity: 0.05;
  }

  100% {
    opacity: 0.05;
  }
}

@media (prefers-reduced-motion: reduce) {
  .dot-matrix-lit {
    animation: none;
    opacity: 0.45;
  }
}
</style>