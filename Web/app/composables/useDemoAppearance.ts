import type { MapAppearance } from "~/utils/demoMapStyle";

/**
 * Light or dark, following the visitor's system the way the app follows the
 * phone's. "light" on the server and until mounted, so the prerendered page
 * matches the site around it.
 */
export function useDemoAppearance() {
  const appearance = ref<MapAppearance>("light");
  let query: MediaQueryList | undefined;
  const update = () => {
    appearance.value = query?.matches ? "dark" : "light";
  };
  onMounted(() => {
    query = window.matchMedia("(prefers-color-scheme: dark)");
    update();
    query.addEventListener("change", update);
  });
  onBeforeUnmount(() => query?.removeEventListener("change", update));
  return appearance;
}
