<script setup lang="ts">
import { Flower2, Map, Sprout } from "@lucide/vue";

/**
 * The tab bar, in Liquid Glass.
 *
 * Floating rather than docked, because iOS 26 tab bars sit over content and
 * refract it — a solid bar pinned to the bottom is the iOS 17 look, and on a
 * map it wastes the bottom of the screen.
 *
 * Plant is a centre action rather than a tab: it is a verb, not a place.
 */
const tab = defineModel<"map" | "garden">({ required: true });

const emit = defineEmits<{ plant: [] }>();

defineProps<{ gardenCount: number; canPlant: boolean }>();
</script>

<template>
  <BaseLiquidGlass
    class="bar"
    :radius="999"
    :displacement="41"
    :blur="0"
    :saturation="150"
    :aberration="0"
    :elasticity="0.1"
  >
    <nav class="bar-inner" aria-label="Demo navigation">
      <button
        class="tab"
        :class="{ active: tab === 'map' }"
        :aria-current="tab === 'map' ? 'page' : undefined"
        @click="tab = 'map'"
      >
        <Map :size="19" />
        <span>Explore</span>
      </button>

      <button
        class="plant"
        :disabled="!canPlant"
        aria-label="Plant a seed"
        @click="emit('plant')"
      >
        <Sprout :size="21" />
      </button>

      <button
        class="tab"
        :class="{ active: tab === 'garden' }"
        :aria-current="tab === 'garden' ? 'page' : undefined"
        @click="tab = 'garden'"
      >
        <span class="icon-wrap">
          <Flower2 :size="19" />
          <span v-if="gardenCount" class="count">{{ gardenCount }}</span>
        </span>
        <span>Garden</span>
      </button>
    </nav>
  </BaseLiquidGlass>
</template>

<style scoped>
.bar {
  position: absolute;
  z-index: 35;
  left: 50%;
  bottom: 34px;
  transform: translateX(-50%);
  /* Sized by its contents, not stretched: the glass host is a flex child
     everywhere else, and here it is the floating thing itself. */
  width: auto;
  flex: 0 0 auto;
  /* A pill, and the pane inside it is one too — the package rounds its own
     element from a number, so the radius is restated here rather than left to
     the 28px default the sheets use. */
  border-radius: 999px;
}

.bar :deep(.glass),
.bar :deep(.glass__warp) {
  border-radius: 999px !important;
}

.bar-inner {
  display: flex;
  align-items: center;
  gap: 6px;
  padding: 7px 9px;
}

.tab {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 3px;
  width: 78px;
  padding: 6px 0;
  border: 0;
  border-radius: 999px;
  background: transparent;
  color: var(--m-ink-2);
  font-family: inherit;
  font-size: 10px;
  font-weight: 600;
  cursor: pointer;
  transition: color 160ms var(--m-enter);
}

.tab.active {
  color: var(--m-accent);
}

.icon-wrap {
  position: relative;
}

.count {
  position: absolute;
  top: -5px;
  right: -11px;
  min-width: 15px;
  padding: 0 4px;
  border-radius: 999px;
  background: var(--m-accent);
  color: var(--m-on-accent);
  font-size: 9px;
  line-height: 15px;
  font-variant-numeric: tabular-nums;
}

.plant {
  display: grid;
  place-items: center;
  width: 50px;
  height: 50px;
  border: 0;
  border-radius: 50%;
  background: var(--m-accent);
  color: var(--m-on-accent);
  cursor: pointer;
  transition: transform 160ms var(--m-enter);
}

.plant:hover {
  transform: scale(1.05);
}

.plant:active {
  transform: scale(0.95);
}

.plant:disabled {
  background: rgb(246 248 245 / 0.12);
  color: var(--m-ink-2);
  cursor: not-allowed;
}
</style>
