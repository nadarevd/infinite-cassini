<script setup lang="ts">
/**
 * iOS status bar. Real clock, because a frozen 9:41 is the one detail that
 * gives away a mockup.
 */
const time = ref("");
let timer: ReturnType<typeof setInterval> | undefined;

function tick() {
  time.value = new Date().toLocaleTimeString([], {
    hour: "numeric",
    minute: "2-digit",
  });
}

onMounted(() => {
  tick();
  timer = setInterval(tick, 10_000);
});

onBeforeUnmount(() => clearInterval(timer));
</script>

<template>
  <div class="status-bar">
    <span class="clock">{{ time }}</span>
    <span class="indicators" aria-hidden="true">
      <svg width="18" height="11" viewBox="0 0 18 11" fill="currentColor">
        <rect x="0" y="7.5" width="3" height="3.5" rx="1" />
        <rect x="4.6" y="5.2" width="3" height="5.8" rx="1" />
        <rect x="9.2" y="2.7" width="3" height="8.3" rx="1" />
        <rect x="13.8" y="0" width="3" height="11" rx="1" />
      </svg>
      <svg width="16" height="11" viewBox="0 0 16 11" fill="currentColor">
        <path
          d="M8 10.4 5.2 7.5a4 4 0 0 1 5.6 0L8 10.4ZM2.6 4.9a7.7 7.7 0 0 1 10.8 0l-1.5 1.6a5.6 5.6 0 0 0-7.8 0L2.6 4.9ZM0 2.3a11.4 11.4 0 0 1 16 0l-1.5 1.6a9.3 9.3 0 0 0-13 0L0 2.3Z"
        />
      </svg>
      <svg width="25" height="12" viewBox="0 0 25 12" fill="none">
        <rect
          x="0.5"
          y="0.5"
          width="21"
          height="11"
          rx="3.2"
          stroke="currentColor"
          stroke-opacity="0.45"
        />
        <rect x="2" y="2" width="15" height="8" rx="1.8" fill="currentColor" />
        <path
          d="M23 4v4a2 2 0 0 0 0-4Z"
          fill="currentColor"
          fill-opacity="0.45"
        />
      </svg>
    </span>
  </div>
</template>

<style scoped>
.status-bar {
  position: absolute;
  inset: 0 0 auto;
  z-index: 30;
  display: flex;
  align-items: center;
  justify-content: space-between;
  height: 54px;
  padding: 0 30px;
  color: var(--m-ink);
  font-size: 15px;
  font-weight: 600;
  font-variant-numeric: tabular-nums;
  pointer-events: none;
  /* The map runs under the status bar, so it needs its own legibility. */
  text-shadow: 0 1px 3px rgb(0 0 0 / 0.45);
}

.clock {
  padding-left: 6px;
}

.indicators {
  display: flex;
  align-items: center;
  gap: 6px;
  filter: drop-shadow(0 1px 3px rgb(0 0 0 / 0.45));
}

/* Hidden in bare mode: the visitor's own status bar is already on screen, and
   two of them stacked is the fastest way to look fake. */
@media (max-width: 760px) {
  .status-bar {
    display: none;
  }
}
</style>
