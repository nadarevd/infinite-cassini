<script setup lang="ts">
import { X } from "@lucide/vue";
import { useGeneralStore } from "~/stores/general";

/** The site's one toast, mounted once in the shell and driven by the general
 *  store. Keyed on the toast id so an identical message fired twice still
 *  re-animates rather than sitting there looking ignored. */
const general = useGeneralStore();
</script>

<template>
  <ClientOnly>
    <Transition name="site-toast">
      <div
        v-if="general.toast"
        :key="general.toast.id"
        class="site-toast"
        role="status"
        aria-live="polite"
      >
        <span>{{ general.toast.message }}</span>
        <button
          type="button"
          class="site-toast-close"
          aria-label="Dismiss"
          @click="general.dismissToast()"
        >
          <X :size="15" />
        </button>
      </div>
    </Transition>
  </ClientOnly>
</template>

<style scoped>
.site-toast {
  position: fixed;
  z-index: 200;
  left: 50%;
  bottom: 28px;
  transform: translateX(-50%);
  display: flex;
  align-items: center;
  gap: 12px;
  max-width: calc(100vw - 32px);
  padding: 12px 12px 12px 20px;
  border-radius: 999px;
  background: #1d2c23;
  color: #f4f5f1;
  font-size: 13px;
  font-weight: 500;
  line-height: 1.4;
  box-shadow: 0 8px 30px #1d2c2333;
}

/* One line, always. "Meadow is coming soon." broke across two lines inside a
   pill, which reads as a paragraph in a bubble rather than a toast. Every
   message the store sends is this short; a long one would push the pill past
   the viewport rather than wrap. */
.site-toast span {
  white-space: nowrap;
}

.site-toast-close {
  display: grid;
  place-items: center;
  width: 26px;
  height: 26px;
  flex-shrink: 0;
  border: 0;
  border-radius: 50%;
  background: #ffffff1a;
  color: inherit;
}

.site-toast-close:hover {
  background: #ffffff2e;
}

.site-toast-enter-active {
  transition: opacity 240ms ease, transform 240ms ease;
}

.site-toast-leave-active {
  transition: opacity 180ms ease, transform 180ms ease;
}

.site-toast-enter-from,
.site-toast-leave-to {
  opacity: 0;
  transform: translate(-50%, 12px);
}

@media (prefers-reduced-motion: reduce) {
  .site-toast-enter-active,
  .site-toast-leave-active {
    transition: opacity 120ms ease;
  }
  .site-toast-enter-from,
  .site-toast-leave-to {
    transform: translateX(-50%);
  }
}
</style>
