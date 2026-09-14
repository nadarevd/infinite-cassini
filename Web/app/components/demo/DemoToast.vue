<script setup lang="ts">
/** One-line confirmation, over the map. Auto-dismisses; the caller owns the
 *  timer so a second toast replaces the first rather than queueing behind it. */
defineProps<{ message: string | null }>();
</script>

<template>
  <Transition name="toast">
    <div v-if="message" class="toast m-glass" role="status">{{ message }}</div>
  </Transition>
</template>

<style scoped>
.toast {
  position: absolute;
  z-index: 44;
  left: 50%;
  bottom: 152px;
  transform: translateX(-50%);
  max-width: 84%;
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
  transform: translate(-50%, 10px);
}
</style>
