<script setup>
import DocSection from '../components/DocSection.vue'
import Callout from '../components/Callout.vue'
</script>

<template>
  <DocSection id="backends" title="Backends &amp; persistence" kicker="One protocol · a mock that's actually a full backend · a Supabase adapter">
    <h3>The contract</h3>
    <p>
      <code>MeadowBackend</code> declares everything the app needs from a data source, grouped exactly like the
      features: seeds (fetch nearby, plant, collect, garden), social (likes, comments, follows), profiles,
      and stats. All methods are <code>async throws</code>, so the UI treats local JSON and remote Postgres identically —
      a slow network and an instant file read look the same at the call site.
    </p>

    <h3>MockBackend — the demo world</h3>
    <p>More than a stub; it's a complete offline backend:</p>
    <ul>
      <li><b>Persistence:</b> one <code>Codable</code> <code>Database</code> struct (profiles, seeds, comments, your collections/likes/follows)
        atomically written to <code>meadow-mock.json</code> in Application Support after every mutation. Your world survives relaunches.</li>
      <li><b>World seeding:</b> on first bootstrap it scatters ~12 blueprint seeds around your location. Each blueprint holds a
        search query ("Fred again Delilah"), persona, offset, age, and social counts — queries are resolved against the
        <em>live</em> iTunes catalog in parallel using a
        <a href="https://developer.apple.com/documentation/swift/taskgroup">TaskGroup</a>, so demo seeds have real artwork
        and playable previews, with a hardcoded fallback track if offline.</li>
      <li><b>Server-side rules, mirrored:</b> <code>collect()</code> rejects your own seeds, expired seeds, and repeats —
        the same validations a real server would run, so swapping backends changes nothing behaviorally.</li>
      <li><b>Community simulator:</b> a 40-second timer occasionally has a fake persona pick up or like one of your seeds —
        driving toasts, milestone messages ("that's 10 pickups! 🎉"), and local notifications so the social loop is feelable solo.</li>
      <li><b>Dev tools:</b> re-scatter seeds around your current position, or nuke everything and re-onboard (Settings → Developer, Debug builds).</li>
    </ul>

    <h3>SupabaseBackend — going live</h3>
    <p>
      A <a href="https://supabase.com/docs/guides/api">PostgREST</a> adapter written with plain URLSession — no Supabase SDK.
      It maps snake_case rows (<code>SeedRow</code>) into Meadow types, uses an RPC (<code>nearby_seeds_v2</code>) for
      geo-queries with per-viewer flags, and keeps a stable per-install UUID as identity until real auth lands. To activate:
    </p>
    <ol class="steps">
      <li><div><b>Run the migration.</b> <small>Paste <code>supabase/migration.sql</code> into your Supabase SQL editor — it extends the
        old sound-seed schema with provider-agnostic seed columns, profiles, likes, comments, follows, and generated lat/lng columns.</small></div></li>
      <li><div><b>Fill in <code>SupabaseConfig</code>.</b> <small>Project URL + anon key at the top of
        <code>Services/SupabaseBackend.swift</code>.</small></div></li>
      <li><div><b>Flip the switch.</b> <small>Settings → Backend → “Use Supabase”, then restart. <code>AppModel.init</code>
        reads the flag and constructs the adapter — if construction throws, it falls back to the mock.</small></div></li>
    </ol>

    <Callout warn icon="🔒" title="Before anything public">
      The migration ships <b>DEV-ONLY permissive
      <a href="https://supabase.com/docs/guides/database/postgres/row-level-security">row-level security policies</a></b>
      because the app has no auth yet (Sign in with Apple via Supabase Auth is the plan). Lock them down before sharing a build.
    </Callout>
  </DocSection>
</template>
