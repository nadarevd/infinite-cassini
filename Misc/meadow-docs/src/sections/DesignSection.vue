<script setup>
import DocSection from '../components/DocSection.vue'
</script>

<template>
  <DocSection id="design" title="Design system &amp; Liquid Glass" kicker="Small tokens, shared components, iOS 26 glass">
    <h3>Theme &amp; components</h3>
    <p>
      <code class="file">Design/Theme.swift</code> keeps tokens deliberately tiny — <code>meadowGreen</code>,
      <code>deepGreen</code>, an artwork-fallback gradient — plus formatting helpers used everywhere
      (<code>relativeShort</code> dates, <code>expiryLabel</code> countdowns, <code>walkLabel</code> distances).
      System colors like <code>secondarySystemBackground</code> do the rest, so dark mode is free.
      <code class="file">Design/Components.swift</code> holds the shared vocabulary: <code>ArtworkView</code>
      (async album art with gradient fallback), <code>AvatarView</code>, <code>StatChip</code>, <code>SeedRowView</code>,
      <code>NowPlayingBar</code>, <code>ToastOverlay</code>, <code>EmptyStateView</code>. Every screen composes these —
      which is why the app feels consistent with no styling duplication.
    </p>

    <h3>Where Liquid Glass is used (and why)</h3>
    <p>
      iOS 26's <a href="https://developer.apple.com/documentation/technologyoverviews/liquid-glass">Liquid Glass</a>
      treatment is reserved for the <em>floating control layer</em> — things hovering over content — never for content itself:
    </p>
    <ul>
      <li><b>The morphing control cluster:</b> the leaf button on the map expands into Plant / Recenter / Simulate-walk buttons.
        Wrapped in a <a href="https://developer.apple.com/documentation/swiftui/glasseffectcontainer"><code>GlassEffectContainer</code></a>
        with <code>glassEffectID</code> on each button, the glass <em>morphs</em> between states instead of fading.</li>
      <li><b>Glass toasts:</b> <code>.glassEffect(.regular, in: .capsule)</code> capsules that drop from the top.</li>
      <li><b>Glass buttons:</b> <code>.buttonStyle(.glass)</code> and <code>.glassProminent</code> for primary actions over the map.</li>
      <li><b>Tab bar behaviors:</b> <code>.tabBarMinimizeBehavior(.onScrollDown)</code> and the now-playing bar as
        <code>tabViewBottomAccessory</code>.</li>
      <li><b>Tinted state:</b> the genre filter's glass gets an accent tint when a filter is active — state you can see at a glance.</li>
    </ul>
    <p>
      Start with Apple's <a href="https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views">Applying Liquid Glass to custom views</a>
      if these APIs are new to you.
    </p>
  </DocSection>
</template>
