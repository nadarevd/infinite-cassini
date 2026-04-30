<template>
  <component
    :is="as"
    class="border"
    :class="[surfaceClass, borderClass, padding, overflowHidden && 'overflow-hidden']"
  >
    <slot />
  </component>
</template>

<script lang="ts">
import { defineComponent } from 'vue';

export default defineComponent({
  name: 'BaseModule',
  props: {
    as: {
      type: String,
      default: 'div',
    },
    padding: {
      type: String,
      default: 'p-4',
    },
    surfaceClass: {
      type: String,
      default: 'bg-ss-surface2',
    },
    borderClass: {
      type: String,
      default: 'border-ss-hairline',
    },
    overflowHidden: {
      type: Boolean,
      default: false,
    },
  },
});
</script>