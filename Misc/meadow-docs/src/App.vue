<script setup>
import { ref, onMounted, onBeforeUnmount } from 'vue'
import { flatNav } from './nav.js'
import SideNav from './components/SideNav.vue'
import TopNav from './components/TopNav.vue'

import OverviewSection from './sections/OverviewSection.vue'
import LayoutSection from './sections/LayoutSection.vue'
import ArchitectureSection from './sections/ArchitectureSection.vue'
import StateSection from './sections/StateSection.vue'
import PatternsSection from './sections/PatternsSection.vue'
import MusicSection from './sections/MusicSection.vue'
import MapSection from './sections/MapSection.vue'
import BackendsSection from './sections/BackendsSection.vue'
import GameplaySection from './sections/GameplaySection.vue'
import DesignSection from './sections/DesignSection.vue'
import RunSection from './sections/RunSection.vue'
import RoadmapSection from './sections/RoadmapSection.vue'

const activeId = ref('overview')
let observer = null

onMounted(() => {
  const ids = new Set(flatNav.map((n) => n.id))
  const targets = Array.from(document.querySelectorAll('main [id]')).filter((el) => ids.has(el.id))
  const visible = {}
  observer = new IntersectionObserver(
    (entries) => {
      entries.forEach((e) => { visible[e.target.id] = e.isIntersecting })
      for (const t of targets) {
        if (visible[t.id]) {
          activeId.value = t.id
          break
        }
      }
    },
    { rootMargin: '-15% 0px -70% 0px' },
  )
  targets.forEach((t) => observer.observe(t))
})

onBeforeUnmount(() => observer?.disconnect())
</script>

<template>
  <TopNav :active="activeId" />
  <div class="mx-auto grid max-w-[1200px] grid-cols-1 px-6 lg:grid-cols-[248px_minmax(0,1fr)] lg:gap-x-12">
    <SideNav :active="activeId" />
    <main class="doc min-w-0 max-w-[76ch] pb-24">
      <OverviewSection />
      <LayoutSection />
      <ArchitectureSection />
      <StateSection />
      <PatternsSection />
      <MusicSection />
      <MapSection />
      <BackendsSection />
      <GameplaySection />
      <DesignSection />
      <RunSection />
      <RoadmapSection />

      <footer class="mt-[72px] border-t border-line pt-5 text-[13px] text-faint">
        Meadow engineering docs · generated July 11, 2026 from the source at <code>Meadow/</code> ·
        SwiftUI + MapKit + Swift Charts + MusicKit, zero third-party dependencies 🌱
      </footer>
    </main>
  </div>
</template>
