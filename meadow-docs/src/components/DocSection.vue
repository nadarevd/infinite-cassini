<script setup>
defineProps({
  id: { type: String, required: true },
  title: { type: String, required: true },
  kicker: { type: String, default: '' },
})
</script>

<template>
  <section :id="id" class="pt-10">
    <h2>{{ title }}</h2>
    <div v-if="kicker" class="kicker">{{ kicker }}</div>
    <slot />
  </section>
</template>
