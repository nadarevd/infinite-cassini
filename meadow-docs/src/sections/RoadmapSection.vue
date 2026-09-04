<script setup>
import DocSection from '../components/DocSection.vue'
import Callout from '../components/Callout.vue'
</script>

<template>
  <DocSection
    id="roadmap"
    title="Where Meadow goes next"
    kicker="Five steps, in dependency order — and an honest account of what's hollow">

    <h3>The state of play</h3>
    <p>
      Meadow has more surface area than plumbing. Five tabs, quests, stats, cosmetics, a paywall and a
      playlist exporter all sit on top of a backend the app isn't pointed at yet. The self-hosted stack
      (Postgres + PostGIS + PostgREST + Better Auth) is deployed and verified, and sign-in now exists —
      but three loops still start and stop:
    </p>
    <ul>
      <li><strong>Following does nothing.</strong> <code>setFollowing</code> writes to the server and nothing anywhere reads it back. No feed, no filter, no consequence.</li>
      <li><strong>Nothing reaches you when the app is closed.</strong> Notifications are local-only, so "someone picked up your seed" can only fire while you're already looking at it.</li>
      <li><strong>Quest rewards are display strings.</strong> The board promises marker skins and bonus drops; nothing is granted.</li>
    </ul>

    <Callout icon="🧭" title="The one risk that outranks every feature">
      A location-based app with no seeds nearby is a blank screen, and blank screens get deleted.
      Density in one neighbourhood beats sparsity across a city. Solve the empty map before adding
      anything else to the tab bar.
    </Callout>

    <h3>1 · Make accounts real</h3>
    <p>
      Sign-in, account deletion and the live backend are built. What remains is pointing the app at the
      server by default, migrating a device-local garden into an account, and proving the thing that
      matters: <strong>two phones seeing each other's seeds.</strong> Until that works, every social
      feature is single-player fiction and none of it can be evaluated.
    </p>

    <h3>2 · Never show an empty map</h3>
    <p>
      When nothing sits within the 200 m discovery radius, widen the query and show the nearest seeds
      dimmed, with a distance and a direction — "3 seeds, 900 m northwest". A dead screen becomes a
      reason to walk. Pair it with a launch <em>neighbourhood</em> rather than a launch city, and
      curated trails so a solo user has something to do on day one.
    </p>

    <h3>3 · Give people a reason to open the app</h3>
    <p>
      Real APNs push, a "while you were away" surface, a feed that finally makes following mean
      something, and quest rewards that actually pay out. This is the step that turns a novelty into a
      habit.
    </p>

    <h3>4 · Ship-readiness</h3>
    <p>
      The App Store gates below, plus the two things worth insisting on now that money and geospatial
      security are in the codebase: <strong>there are no tests</strong>, and there's no crash reporting,
      so today there's no way to know the app broke for someone.
    </p>

    <div class="tblwrap"><table>
      <tbody>
        <tr><th>Gate</th><th>Guideline</th><th>Status</th></tr>
        <tr><td>UGC moderation — report, block, filter</td><td>1.2</td><td>Not started. Seed messages and comments are user-written; this is a common rejection.</td></tr>
        <tr><td>In-app account deletion</td><td>5.1.1(v)</td><td>Done — cascades every seed, like, comment and follow.</td></tr>
        <tr><td><code>PrivacyInfo.xcprivacy</code></td><td>Required API reasons</td><td>Missing. The app uses UserDefaults and file timestamps.</td></tr>
        <tr><td>Live Terms &amp; Privacy URLs</td><td>3.1.2</td><td>Linked from the paywall and auth screen; the pages don't exist yet.</td></tr>
        <tr><td>App Privacy nutrition label</td><td>—</td><td>Pending. Precise location is sensitive data.</td></tr>
        <tr><td>StoreKit products live</td><td>3.1.1</td><td>Configured locally; needs the paid programme and App Store Connect.</td></tr>
      </tbody>
    </table></div>

    <h3>5 · Make premium worth paying for, and measure it</h3>
    <p>
      The current perks are all <em>more of what you already do</em>, which only converts people who are
      already attached. The feature most likely to convert isn't built: <strong>seed analytics</strong> —
      who picked up your song, where, and when. It turns planting's emotional payoff into something you
      can see, and unlike a bigger discovery radius it <em>increases</em> supply instead of undermining
      the walk. Then instrument the funnel: the paywall already knows which limit triggered it, so which
      gate converts is a question you can answer rather than guess.
    </p>

    <Callout warn icon="🚧" title="Sequencing">
      Don't build a sixth surface before step 1. Adding features to an app whose social layer isn't
      connected widens the gap between what Meadow looks like and what it does.
    </Callout>
  </DocSection>
</template>
