<script setup>
import DocSection from '../components/DocSection.vue'
</script>

<template>
  <DocSection id="layout" title="Project layout" kicker="Where everything lives">
    <p>
      The project is one Xcode target, organized by <em>role</em> rather than by feature.
      If you remember one thing: <b>Views ask, AppModel decides, Services do.</b>
    </p>
<pre class="tree" v-pre><code>Meadow/
├── <span class="d">App/</span>        MeadowApp (entry point), RootView <span class="c">— tabs, toast overlay, onboarding gate</span>
├── <span class="d">Models/</span>     Seed, MusicTrack, UserProfile, Quest <span class="c">— plain value types + GameRules knobs</span>
├── <span class="d">Services/</span>   ITunesCatalog, AppleMusicCatalog, MockBackend, SupabaseBackend,
│               LocationService, PreviewPlayer, NotificationService, MockFixtures
├── <span class="d">State/</span>      AppModel <span class="c">(the brain)</span>, ToastCenter
├── <span class="d">Design/</span>     Theme <span class="c">(tokens)</span>, Components <span class="c">(shared views)</span>
└── <span class="d">Views/</span>      Explore / Garden / Quests / Stats / Profile / Settings /
                Paywall / Welcome
supabase/migration.sql   <span class="c">— schema for the (optional) live backend</span></code></pre>
    <ul>
      <li><b>Models</b> are simple <a href="https://docs.swift.org/swift-book/documentation/the-swift-programming-language/classesandstructures/">structs</a> — data with a few computed helpers, no behavior that touches the network or disk.</li>
      <li><b>Services</b> wrap the outside world: GPS, audio, HTTP APIs, notifications, storage.</li>
      <li><b>State</b> holds the one shared object every screen talks to (<code>AppModel</code>).</li>
      <li><b>Views</b> are pure SwiftUI — they render state and forward user intent; they never talk to a service directly (with one deliberate exception covered in <a href="#state">State management</a>).</li>
    </ul>
  </DocSection>
</template>
