<script setup lang="ts">
import { ChevronRight, Quote } from "@lucide/vue";
import { useDemoStore } from "~/stores/demo";
import { relativeShort, type DemoSeed } from "~/stores/demo";

/**
 * The seed sheet: everything about one planted song.
 *
 * Section order follows the app — header, stats, the planter's message, the
 * action row, who planted it, then comments — because that order is the app's
 * argument: what it is, how it has done, why it was left, what you can do,
 * who left it, what people said.
 */
const props = defineProps<{ seed: DemoSeed | null }>();

const emit = defineEmits<{
  close: [];
  collect: [seed: DemoSeed];
  walkTo: [seed: DemoSeed];
}>();

const demo = useDemoStore();

/** Read through the store rather than the prop: likes, comments and collects
 *  mutate the stored seed, and the sheet must show the live one. */
const seed = computed(() =>
  props.seed ? demo.seeds.find((entry) => entry.id === props.seed!.id) ?? null : null,
);
</script>

<template>
  <DemoSheet
    :open="!!seed"
    :title="seed ? 'Seed details' : ''"
    glass
    :show-close="false"
    @close="emit('close')"
  >
    <template v-if="seed">
      <DemoSeedSheetHeader :seed="seed" @close="emit('close')" />
      <DemoSeedSheetStats :seed="seed" />

      <p v-if="seed.message" class="message">
        <Quote :size="13" class="quote-mark" />
        {{ seed.message }}
      </p>

      <DemoSeedSheetActions
        :seed="seed"
        @collect="emit('collect', seed!)"
        @walk-to="emit('walkTo', seed!)"
      />

      <div class="planter">
        <DemoAvatar :person-id="seed.planterId" :size="30" />
        <span class="planter-text">
          <span class="planter-name">{{ demo.person(seed.planterId).displayName }}</span>
          <span class="planter-when">Planted {{ relativeShort(seed.createdAt) }}</span>
        </span>
        <ChevronRight :size="17" class="planter-chevron" />
      </div>

      <DemoSeedSheetComments :seed="seed" />
    </template>
  </DemoSheet>
</template>

<style scoped>
.message {
  display: flex;
  align-items: flex-start;
  gap: 9px;
  margin: 14px 0 0;
  padding: 14px 15px;
  border-radius: 17px;
  background: rgb(246 248 245 / 0.07);
  border: 1px solid rgb(246 248 245 / 0.07);
  font-size: 14px;
  line-height: 1.5;
}

.quote-mark {
  flex-shrink: 0;
  margin-top: 3px;
  color: var(--m-accent);
}

.planter {
  display: flex;
  align-items: center;
  gap: 11px;
  margin-top: 12px;
  padding: 10px 13px 10px 10px;
  border-radius: 17px;
  background: rgb(246 248 245 / 0.07);
  border: 1px solid rgb(246 248 245 / 0.07);
}

.planter-text {
  flex: 1;
  min-width: 0;
  display: flex;
  flex-direction: column;
  gap: 1px;
}

.planter-name {
  font-size: 14.5px;
  font-weight: 600;
}

.planter-when {
  font-size: 11.5px;
  color: var(--m-ink-2);
}

.planter-chevron {
  color: var(--m-ink-2);
  flex-shrink: 0;
}
</style>
