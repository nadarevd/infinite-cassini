<script setup>
// Hero graphic that doubles as real documentation: the pulsing user dot
// walks a dashed path past the three growth stages from Seed.growthStage,
// using the actual ring colors and sizes from SeedMarkerView.swift.
const stages = [
  { label: 'Sprout', caption: '< 3 pickups', color: '#1E8A4C', size: 40 },
  { label: 'Bloom', caption: '3–9 pickups', color: '#F29A4D', size: 46 },
  { label: 'Tree', caption: '10+ pickups', color: '#F2C74D', size: 52 },
]
</script>

<template>
  <div
    class="mb-2 mt-10 overflow-x-auto rounded-[20px] border border-line bg-raise px-6 pb-5 pt-7 shadow-card"
    role="img"
    aria-label="Diagram: the user dot walks a dashed path past three seed markers that grow from sprout to bloom to tree as they get picked up."
  >
    <div class="flex min-w-[480px] items-end justify-between gap-2">
      <div class="flex flex-col items-center gap-2">
        <div class="you mb-6"></div>
        <div class="stage-cap"><b>You</b>pulsing blue dot</div>
      </div>

      <template v-for="stage in stages" :key="stage.label">
        <div class="path-link"></div>
        <div class="flex flex-col items-center">
          <div
            class="grid place-items-center rounded-full text-white shadow-md"
            :style="{
              width: stage.size + 'px',
              height: stage.size + 'px',
              border: '3px solid ' + stage.color,
              background: 'linear-gradient(135deg, #2A734D, #143526)',
            }"
          >♪</div>
          <div class="h-[9px] w-[3px]" :style="{ background: stage.color }"></div>
          <div class="h-1 w-3 rounded-full opacity-45" :style="{ background: stage.color }"></div>
          <div class="stage-cap mt-2"><b>{{ stage.label }}</b>{{ stage.caption }}</div>
        </div>
      </template>
    </div>
    <div class="mx-1 mt-3.5 text-[12.5px] text-faint">
      The actual growth logic from <code>Seed.growthStage</code>: seeds visually grow on everyone's map
      as more people pick them up. Markers are album art in a ring, with a little stem so they feel
      planted (<code class="file">Views/Explore/SeedMarkerView.swift</code>).
    </div>
  </div>
</template>

<style scoped>
.path-link {
  flex: 1;
  min-width: 24px;
  margin-bottom: 34px;
  border-top: 2px dashed var(--faint);
  opacity: 0.55;
}
.you {
  position: relative;
  width: 18px;
  height: 18px;
  border-radius: 50%;
  background: var(--sky);
  border: 3px solid var(--ground-raise);
  box-shadow: 0 0 0 1px var(--line), 0 2px 6px rgba(0, 0, 0, 0.25);
}
.you::after {
  content: "";
  position: absolute;
  inset: -12px;
  border-radius: 50%;
  background: color-mix(in srgb, var(--sky) 22%, transparent);
  animation: pulse 1.6s ease-in-out infinite alternate;
}
@keyframes pulse {
  from { transform: scale(0.7); opacity: 0.8; }
  to { transform: scale(1.15); opacity: 0.25; }
}
.stage-cap {
  text-align: center;
  font-size: 12px;
  color: var(--muted);
  line-height: 1.35;
}
.stage-cap b {
  display: block;
  color: var(--ink);
  font-size: 12.5px;
}
</style>
