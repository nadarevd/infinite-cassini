<script setup>
import DocSection from '../components/DocSection.vue'
</script>

<template>
  <DocSection id="patterns" title="Design patterns" kicker="The same few ideas, applied consistently">
    <p>
      Meadow scales by repeating a small set of patterns everywhere, so once you've seen one subsystem
      you can predict how the others work.
    </p>

    <h3>1 · Normalize at the edges</h3>
    <p>
      Every external payload is converted into a Meadow-owned type <em>immediately</em>, inside the adapter.
      The app has exactly one track shape (<code>MusicTrack</code>), one seed shape (<code>Seed</code>) — whether the
      bytes came from iTunes, MusicKit, a JSON file, or Postgres:
    </p>
<pre v-pre><code><span class="fname">Services/ITunesCatalog.swift — iTunes JSON in, MusicTrack out</span><span class="k">func</span> <span class="f">asTrack</span>() -&gt; <span class="t">MusicTrack</span>? {
    <span class="k">guard let</span> trackId, <span class="k">let</span> trackName, <span class="k">let</span> artistName <span class="k">else</span> { <span class="k">return nil</span> }
    <span class="k">return</span> <span class="t">MusicTrack</span>(
        provider: .previewCatalog,
        providerTrackID: <span class="t">String</span>(trackId),
        title: trackName,
        artistName: artistName,
        <span class="c">// 100×100 artwork URL upgraded to 300×300 — same CDN asset</span>
        artworkURL: artworkUrl100.<span class="f">flatMap</span> { <span class="t">URL</span>(string: $0.<span class="f">replacingOccurrences</span>(of: <span class="s">"100x100"</span>, with: <span class="s">"300x300"</span>)) },
        previewURL: previewUrl.<span class="f">flatMap</span>(<span class="t">URL</span>.<span class="k">init</span>(string:)), <span class="c">/* … */</span>)
}</code></pre>
    <p>
      The pair <code>(provider, providerTrackID)</code> makes tracks portable across services — a seed planted
      from the free catalog still knows its Apple Music identity (more in <a href="#music">Music</a>).
    </p>

    <h3>2 · Protocol + adapter + factory</h3>
    <p>
      Both replaceable subsystems follow the identical recipe:
      a <b>protocol</b> defines the capability, <b>adapters</b> implement it per vendor, and a
      <b>factory</b> picks the adapter from settings:
    </p>
<pre v-pre><code><span class="fname">Services/MusicCatalog.swift</span><span class="k">protocol</span> <span class="t">MusicCatalog</span>: <span class="t">Sendable</span> {
    <span class="k">var</span> kind: <span class="t">MusicProviderKind</span> { <span class="k">get</span> }
    <span class="k">func</span> <span class="f">search</span>(_ query: <span class="t">String</span>, limit: <span class="t">Int</span>) <span class="k">async throws</span> -&gt; [<span class="t">MusicTrack</span>]
}

<span class="k">enum</span> <span class="t">MusicCatalogFactory</span> {
    <span class="k">static func</span> <span class="f">catalog</span>(for kind: <span class="t">MusicProviderKind</span>) -&gt; <span class="t">MusicCatalog</span> {
        <span class="k">switch</span> kind {
        <span class="k">case</span> .previewCatalog: <span class="k">return</span> <span class="t">ITunesCatalog</span>()
        <span class="k">case</span> .appleMusic:     <span class="k">return</span> <span class="t">AppleMusicCatalog</span>()
        <span class="k">case</span> .spotify, .youtubeMusic: <span class="k">return</span> <span class="t">ITunesCatalog</span>() <span class="c">// until adapters land</span>
        }
    }
}</code></pre>
    <p>Backends mirror this: <code>MeadowBackend</code> protocol → <code>MockBackend</code> / <code>SupabaseBackend</code>, chosen in <code>AppModel.init</code>.</p>

    <h3>3 · AppModel as a facade</h3>
    <p>
      Views call <em>one</em> friendly method; <code>AppModel</code> orchestrates the messy parts.
      <code>plantSeed(track:message:)</code> alone checks the GPS fix, enforces the weekly free limit, picks
      the right lifetime (7 vs 30 days), calls the backend, updates three seed arrays, bumps counters,
      shows a toast, and refreshes quests. Views stay dumb; policy lives in one file.
    </p>

    <h3>4 · Single source of truth per concern</h3>
    <div class="tblwrap"><table>
      <tbody>
        <tr><th>Question</th><th>The only answer</th></tr>
        <tr><td>Where is the player?</td><td><code>LocationService.currentCoordinate</code> (GPS <em>or</em> simulator — callers can't tell)</td></tr>
        <tr><td>What's playing?</td><td><code>PreviewPlayer.nowPlaying</code> — every play button in the app reflects it</td></tr>
        <tr><td>Game balance numbers?</td><td><code>GameRules</code> — all radii, limits, lifetimes in one enum</td></tr>
        <tr><td>This week's quests?</td><td><code>QuestFactory</code> — deterministic per week (Monday reset)</td></tr>
      </tbody>
    </table></div>
<pre v-pre><code><span class="fname">Models/Seed.swift — every tuning knob, one place</span><span class="k">enum</span> <span class="t">GameRules</span> {
    <span class="k">static let</span> discoveryRadius: <span class="t">CLLocationDistance</span> = <span class="n">200</span>  <span class="c">// see seeds within</span>
    <span class="k">static let</span> collectRadius:   <span class="t">CLLocationDistance</span> = <span class="n">25</span>   <span class="c">// collect within</span>
    <span class="k">static let</span> refetchDistance: <span class="t">CLLocationDistance</span> = <span class="n">60</span>   <span class="c">// refetch after moving</span>
    <span class="k">static let</span> freeWeeklyDropLimit = <span class="n">5</span>
    <span class="k">static let</span> freeSeedLifetime:    <span class="t">TimeInterval</span> = <span class="n">7</span> * <span class="n">24</span> * <span class="n">3600</span>
    <span class="k">static let</span> premiumSeedLifetime: <span class="t">TimeInterval</span> = <span class="n">30</span> * <span class="n">24</span> * <span class="n">3600</span>
}</code></pre>

    <h3>5 · Graceful degradation &amp; clean seams</h3>
    <p>Features that need money or infrastructure are <em>fully written</em> but fail softly, each behind a seam:</p>
    <ul>
      <li><b>MusicKit</b> throws a human-readable error steering you to the free catalog until the paid developer program is enabled.</li>
      <li><b>Supabase</b> refuses to construct unless configured — <code>AppModel</code> catches that and falls back to the mock.</li>
      <li><b>StoreKit</b> is mocked with a local <code>isPremium</code> flag so every premium code path is testable end-to-end today.</li>
      <li><b>Push notifications</b> are local-only; <code>NotificationService</code> call sites won't change when APNs arrives.</li>
    </ul>

    <h3>6 · The <code>decorated()</code> pattern</h3>
    <p>
      Seeds are shared, but "did <em>I</em> like/collect this?" is per-viewer. Backends stamp those flags
      (<code>isCollectedByMe</code>, <code>isLikedByMe</code>, <code>collectedAt</code>) onto each seed before handing it
      to the UI — the mock does it in a <code>decorated(_:)</code> helper, Supabase does it in its
      <code>nearby_seeds_v2</code> RPC. Views never join data themselves.
    </p>
  </DocSection>
</template>
