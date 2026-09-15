/**
 * The clock behind every looping scene on the site.
 *
 * A looping animation that runs while nobody is looking is just a battery
 * drain, and one that runs for somebody who asked for less motion is a bug. So
 * every scene is paused by default and only allowed to run when it is both on
 * screen and permitted to move.
 *
 * Callers bind `root` to the element to watch and `running` to a class that
 * flips `animation-play-state`. Nothing here starts a timer — the CSS owns the
 * timeline, this only decides whether it ticks.
 */
export function useSceneLoop(threshold = 0.35) {
  const root = ref<HTMLElement>();
  const running = ref(false);
  /** True once we know the visitor asked for less motion. */
  const reduced = ref(false);
  let observer: IntersectionObserver | undefined;

  onMounted(() => {
    const reduceMotion = window.matchMedia?.("(prefers-reduced-motion: reduce)");
    if (reduceMotion?.matches) {
      reduced.value = true;
      return;
    }

    // Without an observer the honest fallback is to run: a scene frozen on its
    // first frame reads as broken, not as restrained.
    if (!root.value || typeof IntersectionObserver === "undefined") {
      running.value = true;
      return;
    }

    observer = new IntersectionObserver(
      ([entry]) => (running.value = entry?.isIntersecting ?? false),
      { threshold },
    );
    observer.observe(root.value);
  });

  onBeforeUnmount(() => observer?.disconnect());

  return { root, running, reduced };
}
