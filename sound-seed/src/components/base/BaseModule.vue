<template>
  <component
    :is="as"
    class="relative isolate border"
    :class="[
      surfaceClass,
      borderClass,
      padding,
      overflowHidden && 'overflow-hidden',
      cornerAccent && 'base-module--corner-accent',
    ]"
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
      default: 'bg-meadow-panel2',
    },
    borderClass: {
      type: String,
      default: 'border-meadow-line',
    },
    overflowHidden: {
      type: Boolean,
      default: false,
    },
    cornerAccent: {
      type: Boolean,
      default: true,
    },
  },
});
</script>

<style scoped>
.base-module--corner-accent {
  box-shadow: inset 0 1px 0 rgba(255, 255, 255, 0.03);
}

.base-module--corner-accent::before,
.base-module--corner-accent::after {
  content: '';
  position: absolute;
  inset: 0;
  pointer-events: none;
}

.base-module--corner-accent::before {
  background:
    linear-gradient(rgba(243, 239, 232, 0.34), rgba(243, 239, 232, 0.34)) left top / 14px 1px no-repeat,
    linear-gradient(rgba(243, 239, 232, 0.34), rgba(243, 239, 232, 0.34)) left top / 1px 14px no-repeat,
    linear-gradient(rgba(243, 239, 232, 0.34), rgba(243, 239, 232, 0.34)) right top / 14px 1px no-repeat,
    linear-gradient(rgba(243, 239, 232, 0.34), rgba(243, 239, 232, 0.34)) right top / 1px 14px no-repeat,
    linear-gradient(rgba(243, 239, 232, 0.34), rgba(243, 239, 232, 0.34)) left bottom / 14px 1px no-repeat,
    linear-gradient(rgba(243, 239, 232, 0.34), rgba(243, 239, 232, 0.34)) left bottom / 1px 14px no-repeat,
    linear-gradient(rgba(243, 239, 232, 0.34), rgba(243, 239, 232, 0.34)) right bottom / 14px 1px no-repeat,
    linear-gradient(rgba(243, 239, 232, 0.34), rgba(243, 239, 232, 0.34)) right bottom / 1px 14px no-repeat;
}

.base-module--corner-accent::after {
  inset: 1px;
  border: 1px solid rgba(255, 255, 255, 0.03);
}
</style>