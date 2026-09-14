<script setup lang="ts">
import { useDemoStore } from "~/stores/demo";

/** Drawn, not photographed: initials on the person's tint. Shipping stock
 *  faces for fictional people is the kind of detail that reads as fake. */
const props = withDefaults(defineProps<{ personId: string; size?: number }>(), {
  size: 28,
});

const demo = useDemoStore();
const person = computed(() => demo.person(props.personId));
</script>

<template>
  <span
    class="avatar"
    :style="{
      width: `${size}px`,
      height: `${size}px`,
      background: person.tint,
      fontSize: `${Math.round(size * 0.36)}px`,
    }"
    :title="person.displayName"
    aria-hidden="true"
    >{{ person.initials }}</span
  >
</template>

<style scoped>
.avatar {
  display: inline-grid;
  place-items: center;
  flex-shrink: 0;
  border-radius: 50%;
  color: #08130b;
  font-weight: 700;
  letter-spacing: 0.01em;
  box-shadow: inset 0 0 0 1px rgb(0 0 0 / 0.18);
}
</style>
