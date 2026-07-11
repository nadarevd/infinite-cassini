<script setup>
import DocSection from '../components/DocSection.vue'
</script>

<template>
  <DocSection id="roadmap" title="Known limitations &amp; roadmap" kicker="Honest edges, each with a prepared seam">
    <div class="tblwrap"><table>
      <tbody>
        <tr><th>Gap</th><th>Today</th><th>The plan</th></tr>
        <tr><td>Real auth</td><td>Device-local identity (mock) / anon role (Supabase)</td><td>Supabase Auth + Sign in with Apple</td></tr>
        <tr><td>Payments</td><td>Mocked <code>isPremium</code> entitlement</td><td>StoreKit 2 once perks/pricing are validated</td></tr>
        <tr><td>Push notifications</td><td>Local notifications only</td><td>APNs (needs paid program + server); call sites won't change</td></tr>
        <tr><td>Background location</td><td>When-in-use only</td><td>Needs paid program entitlements</td></tr>
        <tr><td>Cosmetics storefront</td><td>Cosmetics work; store is a stub</td><td>Storefront UI + quest-reward granting</td></tr>
        <tr><td>Marker clustering</td><td>Fine at play-scale zoom</td><td>Cluster seeds when zoomed far out</td></tr>
        <tr><td>Spotify / YT Music</td><td>Payloads already compatible</td><td>One adapter each, when APIs allow</td></tr>
      </tbody>
    </table></div>
    <p>
      The pattern across the whole roadmap: nothing blocked is <em>architecturally</em> blocked. Each missing piece
      is behind a protocol, a factory, or a single flag — the expensive part (the seams) is already paid for.
    </p>
  </DocSection>
</template>
