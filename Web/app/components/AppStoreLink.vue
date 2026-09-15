<script setup lang="ts">
import { useGeneralStore } from "~/stores/general";

/**
 * A call-to-action that will one day open the App Store.
 *
 * Still named AppStoreLink because that is what it is for, but it renders a
 * button rather than an anchor: there is no App Store page to link to yet, and
 * an `<a>` with nowhere to go is a broken promise to anyone using a screen
 * reader or middle-clicking it. What happens on click belongs to the general
 * store, so the whole site changes together when Meadow ships.
 */
const general = useGeneralStore();
</script>

<template>
  <button type="button" class="app-store-link" @click="general.onCTAClick()">
    <slot />
  </button>
</template>

<style scoped>
/* Most callers pass `.button`, which brings its own layout and must win — hence
   the :not(). This reset is only for the bare uses, like the footer's link
   list, so they sit like the links around them, not like a form control. */
.app-store-link:not(.button) {
  display: inline-flex;
  align-items: center;
  gap: 10px;
  padding: 0;
  border: 0;
  background: none;
  text-align: left;
}
</style>
