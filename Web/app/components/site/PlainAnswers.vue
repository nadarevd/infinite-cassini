<script setup lang="ts">
/** Questions that open in place. Dots between them, as on the walking route. */
defineProps<{ items: { question: string; answer: string }[] }>()
const open = ref<number | null>(0)
const id = useId()
</script>

<template>
  <ul class="answers">
    <li v-for="(q, i) in items" :key="q.question" :class="{ on: open === i }">
      <h3>
        <button :id="`${id}-q${i}`" type="button" :aria-expanded="open === i" :aria-controls="`${id}-a${i}`" @click="open = open === i ? null : i">
          <span>{{ q.question }}</span>
          <span class="sign" aria-hidden="true" />
        </button>
      </h3>
      <div :id="`${id}-a${i}`" class="fold" role="region" :aria-labelledby="`${id}-q${i}`">
        <div><p>{{ q.answer }}</p></div>
      </div>
    </li>
  </ul>
</template>

<style scoped>
.answers { list-style: none; margin: 0; padding: 0; }
li { background: radial-gradient(circle, rgb(10 60 30 / 0.32) 0.9px, transparent 1.3px) 0 100% / 8px 3px repeat-x; }
h3 { margin: 0; font: inherit; }
button { width: 100%; display: flex; align-items: center; justify-content: space-between; gap: 24px; padding: 19px 0; border: 0; background: none; color: var(--deep); font-family: inherit; font-size: 18px; font-weight: 500; line-height: 1.35; letter-spacing: -0.005em; text-align: left; cursor: pointer; }
button:hover { color: #087533; }
button:focus-visible { outline: 3px solid var(--leaf); outline-offset: 2px; border-radius: 6px; }
.sign { position: relative; flex: none; width: 16px; height: 16px; }
.sign::before, .sign::after { content: ''; position: absolute; left: 0; top: 7px; width: 16px; height: 2px; border-radius: 1px; background: var(--leaf); transition: transform 320ms cubic-bezier(0.3, 1.5, 0.5, 1); }
.sign::after { transform: rotate(90deg); }
.on .sign::after { transform: rotate(0deg); }
.fold { display: grid; grid-template-rows: 0fr; visibility: hidden; transition: grid-template-rows 300ms ease, visibility 300ms; }
.on .fold { grid-template-rows: 1fr; visibility: visible; }
.fold > div { overflow: hidden; min-height: 0; }
.fold p { max-width: 58ch; margin: 0; padding: 0 40px 22px 0; color: var(--soft); font-size: 17px; line-height: 1.55; text-wrap: pretty; }
@media (prefers-reduced-motion: reduce) { .fold, .sign::before, .sign::after { transition: none; } }
</style>
