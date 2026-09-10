<script setup>
import DocSection from '../components/DocSection.vue'
import ArchDiagram from '../components/ArchDiagram.vue'
import Callout from '../components/Callout.vue'
</script>

<template>
  <DocSection id="architecture" title="Architecture overview" kicker="Layers, and why they exist">
    <p>
      Meadow uses a modern SwiftUI architecture often called <b>MV</b> (Model–View): instead of one
      ViewModel per screen, there is a single observable app model injected into the view tree, plus
      protocol-shaped seams for anything replaceable. Apple describes this style in
      <a href="https://developer.apple.com/documentation/swiftui/managing-model-data-in-your-app">Managing model data in your app</a>.
    </p>

    <ArchDiagram />

    <h3>Why this shape?</h3>
    <ul>
      <li>
        <b>One brain, many faces.</b> All five tabs render <em>the same</em> <code>AppModel</code>.
        Collect a seed on the map, and the Garden, Stats, and Quests tabs update automatically —
        no notifications, no manual syncing between screens.
      </li>
      <li>
        <b>Protocol seams where change is expected.</b> Music providers and backends are the two
        things guaranteed to change (Spotify's API lockdown already forced one migration).
        They're hidden behind <a href="https://docs.swift.org/swift-book/documentation/the-swift-programming-language/protocols/">protocols</a>,
        so swapping one means writing one adapter, touching nothing else.
      </li>
      <li>
        <b>Zero third-party dependencies.</b> Even the Supabase adapter is plain
        <a href="https://developer.apple.com/documentation/foundation/urlsession">URLSession</a> —
        no SDK to version-chase.
      </li>
      <li>
        <b><code>@MainActor</code> everywhere state lives.</b> <code>AppModel</code>, both backends, and all
        services are pinned to the main actor, so UI state is never mutated from a background thread.
        Anything slow (network, GPS) happens inside <code>async</code> functions the UI awaits.
        New to <code>async/await</code>? Start with
        <a href="https://docs.swift.org/swift-book/documentation/the-swift-programming-language/concurrency/">Swift Concurrency</a>.
      </li>
    </ul>

    <Callout icon="🌱" title="In plain terms">
      A <em>protocol</em> is a job description ("a backend must be able to fetch nearby seeds,
      plant, collect…"). A concrete class like <code>MockBackend</code> is an employee who can do that job.
      <code>AppModel</code> only ever reads the job description, so employees are interchangeable.
    </Callout>
  </DocSection>
</template>
