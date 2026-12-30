<script setup lang="ts">
/**
 * Get Meadow, as a record leaning on the shelf. The sleeve changes every few
 * seconds; pointing at the button pulls the record out and spins it.
 */
import { ALBUMS } from '~/site/albums'

const PICKS = [0, 5, 2, 12, 8, 17].map(i => ALBUMS[i % ALBUMS.length]!)
const { root, running } = useSceneLoop(0)
const at = ref(0)
let timer: ReturnType<typeof setInterval> | undefined
watch(running, (on) => {
  clearInterval(timer)
  if (on) timer = setInterval(() => { at.value = (at.value + 1) % PICKS.length }, 4200)
})
onBeforeUnmount(() => clearInterval(timer))
const album = computed(() => PICKS[at.value]!)
</script>

<template>
  <span ref="root" class="get">
    <AppStoreLink class="get-link">
      <span class="record" aria-hidden="true">
        <span class="disc" :style="{ '--tint': album.tint }" />
        <span class="sleeve">
          <Transition name="flick">
            <img :key="at" :src="album.art.replaceAll('{s}', '200')" alt="" width="50" height="50">
          </Transition>
        </span>
      </span>
      <span class="word">Get Meadow</span>
    </AppStoreLink>
  </span>
</template>

<style scoped>
.get { display: inline-flex; }
.get-link:not(.button) {
  position: relative; gap: 0; height: 46px; padding: 0 20px 0 74px; border-radius: 12px;
  background: var(--cta, #00421d); color: var(--cta-ink, #fff); text-decoration: none; white-space: nowrap;
  transition: padding 420ms cubic-bezier(0.3, 1.3, 0.5, 1), background 240ms, color 240ms;
}
.word { font-family: "Archivo Variable", "Arial Black", sans-serif; font-weight: 900; font-size: 14px; line-height: 1; font-stretch: 125%; letter-spacing: -0.02em; text-transform: uppercase; }
/* Taller than the button, so it stands out of it. */
.record { position: absolute; left: 12px; bottom: 5px; width: 50px; height: 50px; transform: rotate(-7deg); transform-origin: 50% 100%; transition: transform 420ms cubic-bezier(0.3, 1.5, 0.5, 1); }
.sleeve { position: absolute; inset: 0; overflow: hidden; border-radius: 3px; background: #0a5a2b; box-shadow: 0 4px 12px rgb(0 25 10 / 0.4); }
.sleeve img { position: absolute; inset: 0; width: 100%; height: 100%; display: block; }
.disc {
  position: absolute; inset: 2px; border-radius: 50%; transform: translateX(6px);
  background:
    radial-gradient(circle, #fff 0 5%, var(--tint) 6% 30%, transparent 31%),
    conic-gradient(from 20deg, transparent 0 8%, rgb(255 255 255 / 0.28) 13%, transparent 19% 58%, rgb(255 255 255 / 0.22) 63%, transparent 69%),
    repeating-radial-gradient(circle, #0c0c0d 0 1.5px, #232326 1.5px 2.5px);
  transition: transform 420ms cubic-bezier(0.3, 1.3, 0.5, 1);
}
.flick-enter-active { transition: transform 460ms cubic-bezier(0.3, 0.9, 0.3, 1); z-index: 1; }
.flick-enter-from { transform: translateY(-100%); }
.flick-leave-active { transition: opacity 460ms; }
@media (hover: hover) {
  .get-link:not(.button):hover { padding-left: 96px; }
  .get-link:hover .record { transform: rotate(0deg) translateY(-3px); }
  .get-link:hover .disc { transform: translateX(26px); animation: spin 1.8s 420ms linear infinite; }
}
.get-link:not(.button):focus-visible { outline: 3px solid var(--gold, #ffc94d); outline-offset: 3px; }
@keyframes spin { from { transform: translateX(26px) rotate(0); } to { transform: translateX(26px) rotate(360deg); } }
@media (max-width: 860px) {
  .get-link:not(.button) { height: 42px; padding: 0 14px 0 60px; }
  .word { font-size: 12px; }
  .record { left: 9px; width: 42px; height: 42px; }
}
@media (prefers-reduced-motion: reduce) {
  .get-link:not(.button), .record, .disc, .flick-enter-active, .flick-leave-active { transition: none; }
  .get-link:hover .disc { animation: none; }
}
</style>
