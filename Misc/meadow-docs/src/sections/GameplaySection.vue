<script setup>
import DocSection from '../components/DocSection.vue'
</script>

<template>
  <DocSection id="gameplay" title="Gameplay systems" kicker="Quests · growth · premium · social">
    <h3>Weekly quests</h3>
    <p>
      <code>QuestFactory</code> generates a deterministic board that resets every Monday 00:00 local time.
      Progress isn't stored per quest — it's <em>recomputed from live state</em> each refresh, which means it can
      never drift out of sync with reality:
    </p>
    <div class="tblwrap"><table>
      <tbody>
        <tr><th>Quest</th><th>Goal</th><th>Progress source</th></tr>
        <tr><td>Forager</td><td class="num">Collect 5 seeds</td><td>Collected seeds with <code>collectedAt</code> ≥ week start</td></tr>
        <tr><td>Green Thumb</td><td class="num">Plant 3 seeds</td><td><code>backend.plantsThisWeek()</code></td></tr>
        <tr><td>Wanderer</td><td class="num">Walk 2 km</td><td>Odometer minus a per-week baseline snapshot</td></tr>
        <tr><td>Eclectic Ears</td><td class="num">3 different genres</td><td>Unique genres among this week's collections</td></tr>
        <tr><td>Good Neighbour</td><td class="num">Like 5 seeds</td><td><code>backend.likesGivenThisWeek()</code></td></tr>
      </tbody>
    </table></div>
    <p>
      Completions are tracked in a persisted set of IDs so the celebration toast (and optional local notification)
      fires exactly once per quest per week.
    </p>

    <h3>Growth, expiry, and scarcity</h3>
    <ul>
      <li><b>Growth stages</b> (sprout → bloom → tree at 3 and 10 pickups) are a computed property on <code>Seed</code> —
        pure data in, bigger marker out.</li>
      <li><b>Expiry:</b> free seeds live 7 days, premium 30. Expired seeds vanish from queries; detail sheets show a countdown.</li>
      <li><b>Weekly drops:</b> free accounts plant 5 seeds/week. <code>remainingDropsThisWeek</code> is <code>nil</code> for premium —
        which is how the UI knows to hide the counter pill entirely.</li>
    </ul>

    <h3>Meadow+ (mocked on purpose)</h3>
    <p>
      The paywall lists real perks (unlimited drops, 30-day seeds, exclusive cosmetics), but "subscribing" just flips
      <code>settings.isPremium</code>. That's deliberate: every premium branch — limits, lifetimes, locked cosmetics — is
      testable end-to-end today, and validating perks/pricing comes before wiring
      <a href="https://developer.apple.com/documentation/storekit">StoreKit 2</a>.
    </p>

    <h3>Social &amp; profiles</h3>
    <p>
      Seeds carry likes, comments (mini-threads), and pickup counts. Profiles have a handle, bio, SF Symbol avatar,
      and a cosmetics system — 7 banner gradients and 4 marker skins, some premium-locked. Optimistic UI updates
      (like counts flip immediately) with the backend as final authority. Local notifications
      (via <a href="https://developer.apple.com/documentation/usernotifications">UserNotifications</a>) fire for pickups,
      milestones, and quest completions — the delivery mechanism swaps to push later without changing call sites.
    </p>

    <h3>Stats</h3>
    <p>
      The Stats tab derives everything on the fly: a computed <code>StatsSummary</code> (planted, collected, pickups
      and likes received, unique artists/genres, km wandered, most popular seed) plus a 7-day planted-vs-collected
      bar chart drawn with <a href="https://developer.apple.com/documentation/charts">Swift Charts</a> from
      <code>backend.activity(days:)</code>.
    </p>
  </DocSection>
</template>
