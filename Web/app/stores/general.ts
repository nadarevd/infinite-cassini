import { defineStore } from "pinia";
import { APP_STORE_RELEASED, APP_STORE_URL } from "~/utils/appStore";

/**
 * Site-wide behaviour that more than one component needs.
 *
 * The call-to-action buttons are the reason this exists. "Get Meadow" appears
 * in the header, the mobile drawer, the hero, the footer, and on four separate
 * pages; before this, each one was an `<a>` pointing at a placeholder App Store
 * id. When the app ships, the behaviour changes in one place here rather than
 * in nine templates.
 */

export interface Toast {
  id: number;
  message: string;
}

/** How long a toast stays up, in milliseconds. */
const TOAST_DURATION = 4000;

export const useGeneralStore = defineStore("general", () => {
  const toast = ref<Toast | null>(null);

  // Held outside the toast so a second call replaces the first rather than
  // letting the earlier timer dismiss the newer message.
  let timer: ReturnType<typeof setTimeout> | undefined;
  let nextId = 0;

  function showToast(message: string) {
    if (timer) clearTimeout(timer);
    toast.value = { id: nextId++, message };
    // No timer on the server: it would never fire, and the toast is rendered
    // client-side anyway.
    if (import.meta.client) {
      timer = setTimeout(() => {
        toast.value = null;
      }, TOAST_DURATION);
    }
  }

  function dismissToast() {
    if (timer) clearTimeout(timer);
    toast.value = null;
  }

  /**
   * Every call-to-action button routes through here — "Get Meadow",
   * "Get Meadow+", "Let's wander", "Find your soundtrack", and the rest.
   *
   * Meadow is not on the App Store yet, so the honest answer is a toast.
   * Flipping `APP_STORE_RELEASED` turns all of them into real links at once.
   */
  function onCTAClick() {
    if (APP_STORE_RELEASED) {
      window.location.href = APP_STORE_URL;
      return;
    }
    showToast("Meadow is coming soon — thanks for your patience.");
  }

  return { toast, showToast, dismissToast, onCTAClick };
});
