<script setup lang="ts">
/**
 * The support address, with the walking route for an
 * underline. When the page opens the blue dot walks along it and a seed drops
 * in where it stops. All CSS, so without motion the seed is simply there.
 */
const EMAIL = 'support@plantasong.com'
const note = ref('')
let timer: ReturnType<typeof setTimeout> | undefined
async function copy() {
  try {
    await navigator.clipboard.writeText(EMAIL)
    note.value = 'Copied'
  }
  catch { note.value = 'Couldn’t copy' }
  clearTimeout(timer)
  timer = setTimeout(() => { note.value = '' }, 2400)
}
onBeforeUnmount(() => clearTimeout(timer))
</script>

<template>
  <div class="write">
    <a class="address" :href="`mailto:${EMAIL}`">{{ EMAIL }}</a>
    <button type="button" class="copy" @click="copy">{{ note || 'Copy address' }}</button>
    <span class="sr" role="status">{{ note }}</span>
    <img class="seed" src="/images/app/markers/hero-glossy.webp" alt="" width="562" height="710">
    <div class="route" aria-hidden="true"><span class="trail" /><span class="you" /></div>
  </div>
</template>

<style scoped>
.write { --seed: clamp(92px, 8.4vw, 120px); display: grid; grid-template-columns: minmax(0, 1fr) auto; justify-items: start; }
.address { grid-area: 1 / 1; align-self: end; color: var(--deep); font-family: "Archivo Variable", "Arial Black", sans-serif; font-weight: 800; font-size: clamp(1.15rem, 2.2vw, 1.9rem); line-height: 1.2; font-stretch: 125%; letter-spacing: -0.035em; text-decoration: none; overflow-wrap: anywhere; }
@media (hover: hover) { .address:hover { text-decoration: underline dotted 0.07em; text-underline-offset: 0.16em; } }
.copy { grid-area: 2 / 1; min-width: 132px; min-height: 44px; margin: 14px 0 26px; padding: 0 16px; border: 0; border-radius: 12px; background: var(--deep); color: #fff; font-family: inherit; font-size: 15px; font-weight: 600; cursor: pointer; }
.copy:hover { background: #00290f; }
.address:focus-visible, .copy:focus-visible { outline: 3px solid var(--deep); outline-offset: 4px; }
.sr { position: absolute; width: 1px; height: 1px; overflow: hidden; clip-path: inset(50%); }
.seed { grid-area: 1 / 2 / 3 / 3; align-self: end; display: block; width: auto; height: var(--seed); transform-origin: 49% 100%; }
.route { grid-area: 3 / 1 / 4 / 3; position: relative; width: 100%; height: 12px;
  background: radial-gradient(circle, var(--walk) 2.5px, transparent 3px) 0 50% / 14px 12px repeat-x; }
/* Ends under the seed's foot: half of a 562 by 710 picture from the right. */
.trail { position: absolute; left: 0; right: calc(var(--seed) * 0.4); top: 3px; height: 6px; border-radius: 3px; background: var(--walk); transform-origin: 0 50%; }
.you { position: absolute; left: calc(100% - var(--seed) * 0.4); top: 50%; box-sizing: border-box; width: 24px; height: 24px; margin: -12px 0 0 -12px; border: 4px solid #fff; border-radius: 50%; background: var(--walk); }
@media (prefers-reduced-motion: no-preference) {
  .trail { animation: walked 1500ms 350ms cubic-bezier(0.5, 0, 0.3, 1) backwards; }
  .you { animation: stroll 1500ms 350ms cubic-bezier(0.5, 0, 0.3, 1) backwards; }
  .seed { animation: drop 720ms 1700ms cubic-bezier(0.3, 0.9, 0.4, 1) backwards; }
}
@keyframes walked { from { transform: scaleX(0); } }
@keyframes stroll { from { left: 0; } }
@keyframes drop {
  0% { transform: translateY(-150px); opacity: 0; }
  50% { transform: scale(1.07, 0.9); opacity: 1; }
  74% { transform: scale(0.98, 1.03); }
  100% { transform: none; }
}
@media (max-width: 860px) {
  .address { grid-column: 1 / 3; }
  .seed { grid-row: 2; margin-top: 12px; }
  .copy { align-self: end; }
}
</style>
