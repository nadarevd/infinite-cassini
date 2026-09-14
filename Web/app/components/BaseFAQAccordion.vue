<script setup lang="ts">
import { Plus } from "@lucide/vue";

/**
 * The site's one accordion.
 *
 * The home page's FAQ was the design worth keeping — hairline rows, a plus
 * that turns into a cross, answers in muted type — and the pricing and
 * resources pages had each invented their own. This is that design, once, for
 * all of them.
 *
 * Built from buttons rather than `<details>`: a details element cannot animate
 * open, because the browser hides its content outright when closed. A button
 * with `aria-expanded` is the same thing to a screen reader and leaves the
 * height ours to animate.
 */
export interface FAQItem {
  question: string;
  answer: string;
}

const props = withDefaults(
  defineProps<{
    items: FAQItem[];
    /** Close the others when one opens. Off by default: comparing two answers
     *  is a normal thing to want to do on a pricing page. */
    single?: boolean;
    /** Index to start open, if any. */
    openAt?: number | null;
  }>(),
  { single: false, openAt: null },
);

const open = ref(new Set<number>(props.openAt === null ? [] : [props.openAt]));

function toggle(index: number) {
  const next = new Set(props.single ? [] : open.value);
  if (open.value.has(index)) next.delete(index);
  else next.add(index);
  open.value = next;
}

const uid = useId();
</script>

<template>
  <div class="faq">
    <div v-for="(item, index) in items" :key="item.question" class="faq-row">
      <h3 class="faq-heading">
        <button
          :id="`${uid}-q${index}`"
          class="faq-question"
          type="button"
          :aria-expanded="open.has(index)"
          :aria-controls="`${uid}-a${index}`"
          @click="toggle(index)"
        >
          <span>{{ item.question }}</span>
          <Plus :size="18" class="faq-icon" :class="{ 'is-open': open.has(index) }" />
        </button>
      </h3>

      <div
        :id="`${uid}-a${index}`"
        class="faq-answer"
        :class="{ 'is-open': open.has(index) }"
        role="region"
        :aria-labelledby="`${uid}-q${index}`"
      >
        <!-- The animated pair: a 0fr→1fr grid row, with the clipping on the
             inner element. Height alone cannot transition from `auto`. -->
        <div class="faq-answer-clip">
          <p class="faq-answer-text">{{ item.answer }}</p>
        </div>
      </div>
    </div>
  </div>
</template>

<style scoped>
.faq-row {
  border-bottom: 1px solid var(--border);
}

.faq-row:first-child {
  border-top: 1px solid var(--border);
}

.faq-heading {
  margin: 0;
  font-size: inherit;
  font-weight: inherit;
}

.faq-question {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 16px;
  width: 100%;
  padding: 22px 0;
  border: 0;
  background: none;
  color: var(--foreground);
  font-family: inherit;
  font-size: 14px;
  font-weight: 400;
  line-height: 1.6;
  text-align: left;
  cursor: pointer;
  transition: color 160ms cubic-bezier(0.23, 1, 0.32, 1);
}

.faq-question:hover {
  color: var(--primary);
}

.faq-question:focus-visible {
  outline: 2px solid var(--primary);
  outline-offset: 3px;
  border-radius: 4px;
}

.faq-icon {
  flex-shrink: 0;
  color: #7b9073;
  transition: transform 260ms cubic-bezier(0.23, 1, 0.32, 1);
}

.faq-icon.is-open {
  transform: rotate(45deg);
}

.faq-answer {
  display: grid;
  grid-template-rows: 0fr;
  transition: grid-template-rows 280ms cubic-bezier(0.23, 1, 0.32, 1);
}

.faq-answer.is-open {
  grid-template-rows: 1fr;
}

.faq-answer-clip {
  overflow: hidden;
}

.faq-answer-text {
  margin: 0 24px 22px 0;
  color: var(--muted-foreground);
  font-size: 13px;
  line-height: 1.9;
  /* Fades and lifts slightly behind the height, so the text arrives after the
     room has been made for it rather than sliding in as a block. */
  opacity: 0;
  transform: translateY(-4px);
  transition:
    opacity 200ms cubic-bezier(0.23, 1, 0.32, 1),
    transform 240ms cubic-bezier(0.23, 1, 0.32, 1);
}

.faq-answer.is-open .faq-answer-text {
  opacity: 1;
  transform: none;
  transition-delay: 60ms;
}

@media (prefers-reduced-motion: reduce) {
  .faq-answer,
  .faq-icon,
  .faq-answer-text {
    transition-duration: 0.01ms;
  }
}
</style>
