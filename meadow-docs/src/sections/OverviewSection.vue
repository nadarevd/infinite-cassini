<script setup>
import GrowthPath from '../components/GrowthPath.vue'

const metaChips = [
  { strong: 'SwiftUI', rest: ' + iOS 26 Liquid Glass' },
  { strong: 'MapKit', rest: ' for SwiftUI' },
  { strong: 'Swift Charts', rest: '' },
  { strong: 'MusicKit', rest: '-ready' },
  { strong: '0', rest: ' third-party dependencies' },
  { strong: '~4,500', rest: ' lines of Swift' },
]
</script>

<template>
  <header id="overview" class="pb-3 pt-14">
    <div class="mb-3.5 text-xs font-bold uppercase tracking-[0.12em] text-accent">
      Meadow · Engineering Documentation
    </div>
    <h1 class="font-display text-[clamp(34px,5.5vw,52px)] font-extrabold tracking-[-0.01em]">
      Music discovery, planted in the real world.
    </h1>
    <p class="mt-[18px] max-w-[58ch] text-[18.5px] text-muted">
      Meadow is a native iOS app where people drop song <em>seeds</em> at real GPS coordinates
      and others walk up to collect them — Pokémon&nbsp;Go, but for music. This site explains
      how every part of it is built, written for a developer who is newer to Swift and SwiftUI.
    </p>
    <div class="mt-6 flex flex-wrap gap-2">
      <span
        v-for="chip in metaChips"
        :key="chip.strong"
        class="rounded-full border border-line bg-raise px-3 py-[5px] text-[12.5px] font-semibold text-muted"
      ><b class="font-bold text-accent">{{ chip.strong }}</b>{{ chip.rest }}</span>
    </div>

    <GrowthPath />

    <h3>The core loop</h3>
    <ol>
      <li><b>Plant</b> — search a song, walk somewhere, drop it with an optional 140-character note.</li>
      <li><b>Discover</b> — seeds within <b>200&nbsp;m</b> of you appear on the Explore map.</li>
      <li><b>Collect</b> — walk within <b>25&nbsp;m</b>; collect manually or let auto-collect grab it.</li>
      <li><b>Grow</b> — your planted seeds gain pickups and likes, level through growth stages, and feed your quests, stats, and garden.</li>
    </ol>
    <p>
      Everything works with <b>no accounts, no API keys, and no server</b>: the app boots into a local
      demo world with ~12 seeds (real artwork, playable 30-second previews) planted around your first GPS fix.
    </p>
  </header>
</template>
