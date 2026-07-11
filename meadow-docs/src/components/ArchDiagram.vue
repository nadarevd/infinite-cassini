<script setup>
import Pill from './Pill.vue'
</script>

<template>
  <div class="my-5 overflow-x-auto">
    <div class="flex min-w-[560px] flex-col">
      <div class="band">
        <div class="band-title">Layer 1 · Presentation</div>
        <div class="band-name">SwiftUI Views</div>
        <div class="mt-2.5 flex flex-wrap gap-1.5">
          <span class="chip">ExploreMapView</span><span class="chip">GardenView</span>
          <span class="chip">QuestsView</span><span class="chip">StatsView</span>
          <span class="chip">MyProfileView</span><span class="chip">SettingsView</span>
          <span class="chip">PaywallView</span><span class="chip">WelcomeView</span>
          <span class="chip">+ sheets (search, drop, seed detail)</span>
        </div>
      </div>

      <div class="flow-arrow">reads state &amp; calls methods via <code>@Environment(AppModel.self)</code></div>

      <div class="band">
        <div class="band-title">Layer 2 · Shared state (“the brain”)</div>
        <div class="band-name"><code>AppModel</code> — <code>@Observable @MainActor</code></div>
        <div class="mt-2.5 flex flex-wrap gap-1.5">
          <span class="chip hi">LocationService</span>
          <span class="chip hi">PreviewPlayer</span>
          <span class="chip hi">ToastCenter</span>
          <span class="chip hi">Settings (persisted)</span>
          <span class="chip">seeds · quests · profile · stats</span>
        </div>
      </div>

      <div class="flow-arrow">talks only to <em>protocols</em> — never to a concrete backend or catalog</div>

      <div class="grid grid-cols-1 gap-3 sm:grid-cols-2">
        <div class="band">
          <div class="band-title">Layer 3a · Data source</div>
          <div class="band-name"><code>MeadowBackend</code> (protocol)</div>
          <div class="mt-2.5 flex flex-col gap-2">
            <div class="adapter"><code>MockBackend</code><Pill status="on">Active</Pill></div>
            <div class="adapter"><code>SupabaseBackend</code><Pill status="doze">Dormant</Pill></div>
          </div>
        </div>
        <div class="band">
          <div class="band-title">Layer 3b · Song search</div>
          <div class="band-name"><code>MusicCatalog</code> (protocol)</div>
          <div class="mt-2.5 flex flex-col gap-2">
            <div class="adapter"><code>ITunesCatalog</code><Pill status="on">Active</Pill></div>
            <div class="adapter"><code>AppleMusicCatalog</code><Pill status="doze">Dormant</Pill></div>
            <div class="adapter"><code>Spotify / YT Music</code><Pill status="plan">Planned</Pill></div>
          </div>
        </div>
      </div>

      <div class="flow-arrow">adapters normalize the outside world into Meadow’s own types</div>

      <div class="band">
        <div class="band-title">Layer 4 · The outside world</div>
        <div class="mt-2.5 flex flex-wrap gap-1.5">
          <span class="chip">JSON file (Application Support)</span>
          <span class="chip">Supabase PostgREST</span>
          <span class="chip">iTunes Search API</span>
          <span class="chip">MusicKit</span>
          <span class="chip">CoreLocation</span>
          <span class="chip">AVPlayer</span>
        </div>
      </div>
    </div>
  </div>
</template>

<style scoped>
.band {
  background: var(--ground-raise);
  border: 1px solid var(--line);
  border-radius: 16px;
  padding: 14px 16px;
  box-shadow: var(--shadow-card);
}
.band-title {
  font-size: 12px;
  text-transform: uppercase;
  letter-spacing: 0.08em;
  color: var(--faint);
  font-weight: 700;
  margin-bottom: 3px;
}
.band-name {
  font-family: var(--font-display);
  font-weight: 700;
  font-size: 15.5px;
}
.band-name :deep(code) {
  font-size: 0.85em;
}
.flow-arrow {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 8px 0 8px 26px;
  color: var(--faint);
  font-size: 12.5px;
}
.flow-arrow::before {
  content: "↓";
  color: var(--accent);
  font-size: 16px;
  font-weight: 700;
}
.adapter {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
  background: var(--ground);
  border: 1px solid var(--line);
  border-radius: 10px;
  padding: 7px 12px;
  font-size: 13px;
}
.adapter :deep(code) {
  background: none;
  padding: 0;
  color: var(--ink);
  font-weight: 600;
}
</style>
