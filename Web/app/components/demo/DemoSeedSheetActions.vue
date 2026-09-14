<script setup lang="ts">
import { Check, Footprints, Heart, ShoppingBasket, Sprout, TimerOff } from "@lucide/vue";
import { useDemoStore } from "~/stores/demo";
import { compactCount, distanceLabel, type DemoSeed } from "~/stores/demo";

/**
 * Like, and the one Collect affordance.
 *
 * Follows `CollectButton.swift`: a *settled* verdict — expired, your own,
 * already collected — is stated as a fact, not offered as a disabled button,
 * because a greyed-out "Collect" on an expired seed says "keep trying", which
 * is a lie. An unsettled verdict is a live button, and "Too far away" comes
 * with the distance and a way to close it.
 */
const props = defineProps<{ seed: DemoSeed }>();

const emit = defineEmits<{ collect: []; walkTo: [] }>();

const demo = useDemoStore();

const reach = computed(() => demo.reach(props.seed));
const settled = computed(() => demo.isSettled(props.seed));
const metres = computed(() => demo.distanceTo(props.seed));
</script>

<template>
  <div class="actions">
    <button
      class="like"
      :class="{ liked: seed.isLikedByMe }"
      :aria-pressed="seed.isLikedByMe"
      :aria-label="seed.isLikedByMe ? 'Unlike this seed' : 'Like this seed'"
      @click="demo.toggleLike(seed.id)"
    >
      <Heart :size="18" :fill="seed.isLikedByMe ? 'currentColor' : 'none'" />
      {{ compactCount(seed.likeCount) }}
    </button>

    <!-- Settled: a statement, not an offer. -->
    <p v-if="settled" class="settled" :class="{ done: reach === 'alreadyCollected' }">
      <Check v-if="reach === 'alreadyCollected'" :size="17" />
      <Sprout v-else-if="reach === 'ownSeed'" :size="17" />
      <TimerOff v-else :size="17" />
      {{ demo.reachLabel(seed) }}
    </p>

    <!-- Collectable. -->
    <button v-else-if="reach === 'collectable'" class="collect" @click="emit('collect')">
      <ShoppingBasket :size="17" />
      Collect
    </button>

    <!-- Too far: say how far, and offer the walk. -->
    <button v-else class="walk" @click="emit('walkTo')">
      <Footprints :size="17" />
      Walk closer · {{ distanceLabel(metres) }}
    </button>
  </div>
</template>

<style scoped>
.actions {
  display: flex;
  align-items: stretch;
  gap: 9px;
  margin-top: 16px;
}

.like,
.collect,
.walk,
.settled {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
  min-height: 48px;
  margin: 0;
  border-radius: 15px;
  font-size: 15px;
  font-weight: 600;
  cursor: pointer;
  transition:
    transform 160ms var(--m-enter),
    background 160ms var(--m-enter);
}

.like {
  gap: 7px;
  padding: 0 17px;
  flex-shrink: 0;
  border: 1px solid rgb(246 248 245 / 0.09);
  background: rgb(246 248 245 / 0.07);
  color: var(--m-ink);
  font-variant-numeric: tabular-nums;
}

.like.liked {
  color: #ff5b7f;
  border-color: rgb(255 91 127 / 0.4);
  background: rgb(255 91 127 / 0.12);
}

.like:active,
.collect:active,
.walk:active {
  transform: scale(0.97);
}

.collect {
  flex: 1;
  border: 0;
  background: var(--m-accent);
  color: var(--m-on-accent);
}

.collect:hover {
  background: #55e57b;
}

.walk {
  flex: 1;
  border: 1px solid rgb(246 248 245 / 0.12);
  background: rgb(246 248 245 / 0.1);
  color: var(--m-ink);
  font-variant-numeric: tabular-nums;
}

.walk:hover {
  background: rgb(246 248 245 / 0.16);
}

.settled {
  flex: 1;
  border: 1px solid rgb(246 248 245 / 0.07);
  background: rgb(246 248 245 / 0.05);
  color: var(--m-ink-2);
  cursor: default;
}

.settled.done {
  color: var(--m-accent);
  border-color: rgb(63 217 104 / 0.35);
  background: rgb(63 217 104 / 0.08);
}
</style>
