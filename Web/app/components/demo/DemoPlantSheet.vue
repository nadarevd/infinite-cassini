<script setup lang="ts">
import { ArrowLeft, MapPin, Sprout } from "@lucide/vue";
import { DEMO_PLACE_NAME, GAME_RULES } from "~/data/demoWorld";
import { useDemoStore } from "~/stores/demo";

/**
 * Planting, in two steps: pick the song, then say why.
 *
 * Two steps rather than one form, per the app's first design principle — one
 * thought per screen. The note is optional and the button says so, because a
 * required note is how you get seeds that say "test".
 */
const props = defineProps<{ open: boolean }>();

const emit = defineEmits<{ close: []; planted: [trackId: string] }>();

const demo = useDemoStore();

const step = ref<"pick" | "note">("pick");
const query = ref("");
const chosenId = ref<string | null>(null);
const message = ref("");

const chosen = computed(() => (chosenId.value ? demo.track(chosenId.value) : null));

const results = computed(() => {
  const q = query.value.trim().toLowerCase();
  if (!q) return demo.plantableTracks;
  return demo.plantableTracks.filter((track) =>
    `${track.title} ${track.artist} ${track.album}`.toLowerCase().includes(q),
  );
});

function choose(trackId: string) {
  chosenId.value = trackId;
  step.value = "note";
}

function plant() {
  if (!chosenId.value) return;
  demo.plant(chosenId.value, message.value, { ...demo.you });
  emit("planted", chosenId.value);
  emit("close");
}

// Reopening starts fresh: a half-finished plant from last time is confusing.
watch(
  () => props.open,
  (open) => {
    if (open) {
      step.value = "pick";
      query.value = "";
      chosenId.value = null;
      message.value = "";
    }
  },
);
</script>

<template>
  <DemoSheet :open="open" title="Plant a seed" glass @close="emit('close')">
    <div class="head">
      <button v-if="step === 'note'" class="back" aria-label="Back to songs" @click="step = 'pick'">
        <ArrowLeft :size="16" />
      </button>
      <div>
        <h2 class="title">{{ step === "pick" ? "Plant a seed" : "Say why" }}</h2>
        <p class="sub">
          <MapPin :size="11" />
          {{ DEMO_PLACE_NAME }} · {{ demo.plantsLeft }} of
          {{ GAME_RULES.freeWeeklyDropLimit }} plants left this week
        </p>
      </div>
    </div>

    <DemoPlantSheetSearch
      v-if="step === 'pick'"
      v-model="query"
      :results="results"
      @choose="choose"
    />

    <div v-else-if="chosen" class="note-step">
      <div class="chosen">
        <img :src="`/images/${chosen.art}.webp`" :alt="chosen.album" class="chosen-art" width="200" height="200" />
        <div>
          <p class="chosen-title">{{ chosen.title }}</p>
          <p class="chosen-artist">{{ chosen.artist }}</p>
        </div>
      </div>

      <textarea
        v-model="message"
        class="note"
        rows="4"
        maxlength="180"
        placeholder="Leave a note for whoever finds it. Optional."
        aria-label="Note for whoever finds this seed"
      />
      <p class="counter">{{ message.length }}/180</p>

      <button class="plant" @click="plant">
        <Sprout :size="17" />
        Plant it here
      </button>
      <p class="fine">
        Drops at your exact spot and lasts
        {{ GAME_RULES.freeSeedLifetimeHours / 24 }} days on the free plan.
      </p>
    </div>
  </DemoSheet>
</template>

<style scoped>
.head {
  display: flex;
  align-items: flex-start;
  gap: 11px;
  padding-bottom: 14px;
}

.back {
  display: grid;
  place-items: center;
  width: 30px;
  height: 30px;
  flex-shrink: 0;
  margin-top: 2px;
  border: 1px solid rgb(246 248 245 / 0.1);
  border-radius: 50%;
  background: rgb(246 248 245 / 0.08);
  color: var(--m-ink);
  cursor: pointer;
}

.title {
  margin: 0;
  font-size: 21px;
  font-weight: 700;
  letter-spacing: -0.4px;
}

.sub {
  display: flex;
  align-items: center;
  gap: 5px;
  margin: 4px 0 0;
  font-size: 11.5px;
  color: var(--m-ink-2);
}

.chosen {
  display: flex;
  align-items: center;
  gap: 13px;
  padding: 12px;
  border: 1px solid rgb(246 248 245 / 0.08);
  border-radius: 17px;
  background: rgb(246 248 245 / 0.07);
}

.chosen-art {
  width: 56px;
  height: 56px;
  border-radius: 12px;
  object-fit: cover;
}

.chosen-title {
  margin: 0;
  font-size: 15px;
  font-weight: 600;
}

.chosen-artist {
  margin: 3px 0 0;
  font-size: 12.5px;
  color: var(--m-ink-2);
}

.note {
  width: 100%;
  margin-top: 14px;
  padding: 13px;
  border: 1px solid rgb(246 248 245 / 0.08);
  border-radius: 15px;
  /* A field inside glass is a darker well, not another pane. */
  background: rgb(4 8 5 / 0.25);
  color: var(--m-ink);
  font-family: inherit;
  font-size: 14px;
  line-height: 1.55;
  resize: none;
}

.note::placeholder {
  color: var(--m-ink-2);
}

.note:focus {
  outline: none;
  border-color: rgb(63 217 104 / 0.5);
}

.counter {
  margin: 6px 2px 0;
  text-align: right;
  font-size: 10.5px;
  color: var(--m-ink-2);
  font-variant-numeric: tabular-nums;
}

.plant {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
  width: 100%;
  min-height: 50px;
  margin-top: 12px;
  border: 0;
  border-radius: 15px;
  background: var(--m-accent);
  color: var(--m-on-accent);
  font-size: 15px;
  font-weight: 600;
  cursor: pointer;
  transition: transform 160ms var(--m-enter);
}

.plant:active {
  transform: scale(0.98);
}

.fine {
  margin: 10px 0 0;
  text-align: center;
  font-size: 11px;
  color: var(--m-ink-2);
}
</style>
