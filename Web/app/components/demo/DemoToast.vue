<script setup lang="ts">
import { vGlass } from "~/utils/demoGlass";

/** One-line confirmation, over the map. Auto-dismisses; the caller owns the
 *  timer so a second toast replaces the first rather than queueing behind it.
 *  Top centre, the one place the full-screen chrome leaves free on a desktop. */
defineProps<{ message: string | null }>();
</script>

<template>
  <Transition name="toast">
    <div v-if="message" v-glass="{ radius: 'capsule' }" class="toast m-lglass" role="status">{{ message }}</div>
  </Transition>
</template>

<style scoped>
.toast {
  position: absolute;
  z-index: 44;
  left: 50%;
  top: 30px;
  transform: translateX(-50%);
  max-width: min(520px, calc(100% - 32px));
  padding: 11px 17px;
  border-radius: 999px;
  font-size: 13px;
  font-weight: 500;
  text-align: center;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.toast-enter-active {
  transition: all 240ms var(--m-enter);
}

.toast-leave-active {
  transition: all 180ms var(--m-enter);
}

.toast-enter-from,
.toast-leave-to {
  opacity: 0;
  transform: translate(-50%, -10px);
}

/* On a phone the top is all chrome; the toast drops below it. */
@media (max-width: 760px) {
  .toast {
    top: calc(max(16px, env(safe-area-inset-top)) + 120px);
    white-space: normal;
  }
}
</style>
