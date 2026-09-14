<script setup lang="ts">
import { Heart, Hourglass, PersonStanding, ShoppingBasket } from "@lucide/vue";
import { useDemoStore } from "~/stores/demo";
import {
  compactCount,
  distanceLabel,
  expiryLabel,
  type DemoSeed,
} from "~/stores/demo";

/**
 * Four tiles: pickups, likes, time left, distance — the app's own set, in the
 * app's own order.
 *
 * Distance belongs here rather than only on the Collect button: it is the
 * number that changes as you walk, and watching it fall is the demo's clearest
 * signal that moving is what does the work.
 */
const props = defineProps<{ seed: DemoSeed }>();

const demo = useDemoStore();

// Expiry counts down, so it has to re-read rather than resolve once.
const now = ref(Date.now());
let timer: ReturnType<typeof setInterval> | undefined;
onMounted(() => {
  timer = setInterval(() => (now.value = Date.now()), 30_000);
});
onBeforeUnmount(() => clearInterval(timer));

const tiles = computed(() => [
  {
    icon: ShoppingBasket,
    value: compactCount(props.seed.pickUpCount),
    label: "pickups",
  },
  { icon: Heart, value: compactCount(props.seed.likeCount), label: "likes" },
  {
    icon: Hourglass,
    value: expiryLabel(props.seed.expiresAt, now.value).replace(" left", ""),
    label: "left",
  },
  {
    icon: PersonStanding,
    value: distanceLabel(demo.distanceTo(props.seed)),
    label: "away",
  },
]);
</script>

<template>
  <div class="stats">
    <div v-for="tile in tiles" :key="tile.label" class="tile">
      <component :is="tile.icon" :size="15" class="icon" />
      <span class="value">{{ tile.value }}</span>
      <span class="label">{{ tile.label }}</span>
    </div>
  </div>
</template>

<style scoped>
.stats {
  display: grid;
  grid-template-columns: repeat(4, minmax(0, 1fr));
  gap: 6px;
  margin-top: 14px;
}

.tile {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 1px;
  padding: 9px 4px 8px;
  border-radius: 14px;
  /* A panel sitting *inside* glass recedes rather than stacking on it. */
  background: rgb(246 248 245 / 0.07);
  border: 1px solid rgb(246 248 245 / 0.07);
  text-align: center;
}

.icon {
  color: var(--m-accent);
  margin-bottom: 3px;
}

.value {
  font-size: 14px;
  font-weight: 600;
  letter-spacing: -0.2px;
  font-variant-numeric: tabular-nums;
  white-space: nowrap;
}

.label {
  font-size: 9.5px;
  color: var(--m-ink-2);
}
</style>
