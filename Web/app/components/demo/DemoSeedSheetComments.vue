<script setup lang="ts">
import { ArrowUp } from "@lucide/vue";
import { useDemoStore } from "~/stores/demo";
import { relativeShort, type DemoSeed } from "~/stores/demo";

/** Seed comments, X-style mini-threads. Yours post instantly and land at the
 *  bottom where you'd expect to see them. */
const props = defineProps<{ seed: DemoSeed }>();

const demo = useDemoStore();
const draft = ref("");
const list = ref<HTMLElement>();

async function send() {
  if (!draft.value.trim()) return;
  demo.addComment(props.seed.id, draft.value);
  draft.value = "";
  await nextTick();
  list.value?.lastElementChild?.scrollIntoView({ block: "nearest", behavior: "smooth" });
}
</script>

<template>
  <section class="comments">
    <h3 class="heading">
      Comments
      <span v-if="seed.comments.length" class="count">{{ seed.comments.length }}</span>
    </h3>

    <p v-if="!seed.comments.length" class="empty">No comments yet — say something nice.</p>

    <ul v-else ref="list" class="list">
      <li v-for="comment in seed.comments" :key="comment.id" class="comment">
        <DemoAvatar :person-id="comment.authorId" :size="26" />
        <div class="body">
          <p class="meta">
            <span class="name">{{ demo.person(comment.authorId).displayName }}</span>
            <span class="when">{{ relativeShort(comment.createdAt) }}</span>
          </p>
          <p class="text">{{ comment.text }}</p>
        </div>
      </li>
    </ul>

    <form class="composer" @submit.prevent="send">
      <DemoAvatar person-id="you" :size="26" />
      <input
        v-model="draft"
        class="input"
        type="text"
        maxlength="140"
        placeholder="Add a comment…"
        aria-label="Add a comment"
      />
      <button class="send" type="submit" :disabled="!draft.trim()" aria-label="Post comment">
        <ArrowUp :size="17" :stroke-width="2.6" />
      </button>
    </form>
  </section>
</template>

<style scoped>
.comments {
  margin-top: 22px;
}

.heading {
  display: flex;
  align-items: center;
  gap: 7px;
  margin: 0 0 11px;
  font-size: 13px;
  font-weight: 600;
  color: var(--m-ink-2);
  text-transform: uppercase;
  letter-spacing: 0.06em;
}

.count {
  display: grid;
  place-items: center;
  min-width: 18px;
  height: 18px;
  padding: 0 5px;
  border-radius: 999px;
  background: rgb(246 248 245 / 0.12);
  color: var(--m-ink);
  font-size: 10px;
  letter-spacing: 0;
}

.empty {
  margin: 0;
  font-size: 13px;
  color: var(--m-ink-2);
}

.list {
  list-style: none;
  margin: 0;
  padding: 0;
  display: flex;
  flex-direction: column;
  gap: 14px;
}

.comment {
  display: flex;
  gap: 10px;
}

.body {
  min-width: 0;
}

.meta {
  display: flex;
  align-items: baseline;
  gap: 7px;
  margin: 0 0 2px;
}

.name {
  font-size: 13px;
  font-weight: 600;
}

.when {
  font-size: 11px;
  color: var(--m-ink-2);
}

.text {
  margin: 0;
  font-size: 13.5px;
  line-height: 1.5;
  overflow-wrap: anywhere;
}

.composer {
  display: flex;
  align-items: center;
  gap: 10px;
  margin-top: 16px;
}

.input {
  flex: 1;
  min-width: 0;
  height: 40px;
  padding: 0 13px;
  border: 1px solid rgb(246 248 245 / 0.08);
  border-radius: 999px;
  /* Inputs are recessed, not raised — inside glass that means a darker well,
     not another pane. */
  background: rgb(4 8 5 / 0.25);
  color: var(--m-ink);
  font-size: 13.5px;
  font-family: inherit;
}

.input::placeholder {
  color: var(--m-ink-2);
}

.input:focus {
  outline: none;
  border-color: rgb(63 217 104 / 0.5);
}

.send {
  display: grid;
  place-items: center;
  width: 40px;
  height: 40px;
  flex-shrink: 0;
  border: 0;
  border-radius: 50%;
  background: var(--m-accent);
  color: var(--m-on-accent);
  cursor: pointer;
}

.send:disabled {
  background: rgb(246 248 245 / 0.1);
  color: var(--m-ink-2);
  cursor: not-allowed;
}
</style>
