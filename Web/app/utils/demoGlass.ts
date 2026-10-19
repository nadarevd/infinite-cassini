import type { Directive } from "vue";
import type { GlassOptions, GlassSurfaceController } from "glassy-liquid/vue";

/**
 * Liquid Glass for the full-screen demo, through glassy-liquid.
 *
 * A directive rather than the library's wrapper components because every
 * floating control here already exists with its own markup, roles and
 * keyboard handling; the directive only lays the glass stack behind it.
 *
 * The library is imported on mount, never at module load, so the prerendered
 * page never evaluates it on the server. Chromium refracts the live map
 * through an SVG backdrop filter. Safari and Firefox cannot refract a live
 * backdrop, and a `<glass-scene>` over MapLibre would need the canvas
 * redrawn with `preserveDrawingBuffer` every frame, so there they get the
 * library's calibrated frost instead.
 *
 * `glass()` adds no press response of its own (the library's `interactive`
 * swell lights the glass from inside, which is the glow the design rules
 * forbid). Presses are a CSS scale instead, in demo.css.
 */
const DEFAULTS: GlassOptions = {
  material: "clear",
  appearance: "dark",
  // Clear glass is nearly invisible over the dark basemap; a little smoke
  // keeps light labels at a readable contrast without frosting the map away.
  fill: "rgb(22 24 26 / 0.46)",
  // A neutral lift, never a coloured one.
  shadow: "0 8px 24px -8px rgb(0 0 0 / 0.5)",
};

type Surface = GlassSurfaceController;
type GlassEl = HTMLElement & { __meadowGlass?: Surface; __meadowGlassDead?: boolean };

let library: Promise<typeof import("glassy-liquid")> | undefined;
function load() {
  library ??= import("glassy-liquid");
  return library;
}

/** True once the library has loaded and laid down its first surface: the
 *  loading screen's last step. */
export const demoGlassReady = ref(false);

export const vGlass: Directive<GlassEl, Partial<GlassOptions> | false | undefined> = {
  async mounted(el, binding) {
    el.__meadowGlassDead = false;
    // `false` opts a shared component's surface out of glass for one use.
    if (binding.value === false) return;
    try {
      const { glass } = await load();
      if (el.__meadowGlassDead) return;
      el.__meadowGlass = glass(el, { ...DEFAULTS, ...binding.value });
      // An attribute, not a class: Vue rewrites `className` on every class
      // binding change and would drop it. demo.css turns the CSS frost off
      // under it so the two materials never stack.
      el.dataset.liquid = "";
    } catch (error) {
      // The controls still work without glass; they fall back to the
      // `.m-lglass` CSS frost they carry anyway.
      console.warn("[demo glass]", error);
    } finally {
      demoGlassReady.value = true;
    }
  },
  updated(el, binding) {
    if (binding.value && JSON.stringify(binding.value) !== JSON.stringify(binding.oldValue)) {
      el.__meadowGlass?.set({ ...DEFAULTS, ...binding.value });
    }
  },
  unmounted(el) {
    el.__meadowGlassDead = true;
    el.__meadowGlass?.destroy();
    delete el.dataset.liquid;
    el.__meadowGlass = undefined;
  },
};
