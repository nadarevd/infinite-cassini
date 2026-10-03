<script setup>
import DocSection from '../components/DocSection.vue'
import Callout from '../components/Callout.vue'
</script>

<template>
  <DocSection id="state" title="State management" kicker="@Observable · Environment · one-way flow">
    <h3>One observable object, injected once</h3>
    <p>
      Meadow uses Swift's <a href="https://developer.apple.com/documentation/observation">Observation framework</a>
      (the <a href="https://developer.apple.com/documentation/observation/observable()"><code>@Observable</code> macro</a>, iOS 17+)
      instead of the older <code>ObservableObject</code>/<code>@Published</code> pattern.
      The entire setup is three small pieces:
    </p>
<pre v-pre><code><span class="fname">App/MeadowApp.swift — create once, inject into the tree</span><span class="k">@main
struct</span> <span class="t">MeadowApp</span>: <span class="t">App</span> {
    <span class="k">@State private var</span> model = <span class="t">AppModel</span>()

    <span class="k">var</span> body: <span class="k">some</span> <span class="t">Scene</span> {
        <span class="t">WindowGroup</span> {
            <span class="t">RootView</span>()
                .<span class="f">environment</span>(model)   <span class="c">// available to every descendant view</span>
        }
    }
}</code></pre>
<pre v-pre><code><span class="fname">State/AppModel.swift — the single source of truth</span><span class="k">@MainActor
@Observable
final class</span> <span class="t">AppModel</span> {
    <span class="k">let</span> location = <span class="t">LocationService</span>()   <span class="c">// where am I?</span>
    <span class="k">let</span> player   = <span class="t">PreviewPlayer</span>()     <span class="c">// what's playing?</span>
    <span class="k">let</span> toasts   = <span class="t">ToastCenter</span>()       <span class="c">// transient messages</span>

    <span class="k">private(set) var</span> backend: <span class="t">MeadowBackend</span>   <span class="c">// protocol, not a class</span>
    <span class="k">private(set) var</span> catalog: <span class="t">MusicCatalog</span>

    <span class="k">private(set) var</span> nearbySeeds:   [<span class="t">Seed</span>] = []
    <span class="k">private(set) var</span> plantedSeeds:  [<span class="t">Seed</span>] = []
    <span class="k">private(set) var</span> collectedSeeds:[<span class="t">Seed</span>] = []
    <span class="c">// … quests, profile, activity, settings</span>
}</code></pre>
<pre v-pre><code><span class="fname">Any view — read it back out of the environment</span><span class="k">struct</span> <span class="t">GardenView</span>: <span class="t">View</span> {
    <span class="k">@Environment</span>(<span class="t">AppModel</span>.<span class="k">self</span>) <span class="k">private var</span> model

    <span class="k">var</span> body: <span class="k">some</span> <span class="t">View</span> {
        <span class="c">// reading model.collectedSeeds subscribes this view to changes</span>
    }
}</code></pre>
    <p>
      The magic of <code>@Observable</code>: SwiftUI tracks <em>exactly which properties each view reads</em>.
      When <code>nearbySeeds</code> changes, only views that read <code>nearbySeeds</code> re-render.
      With the old <code>ObservableObject</code>, any published change re-evaluated every subscriber.
      (Apple's <a href="https://developer.apple.com/documentation/swiftui/migrating-from-the-observable-object-protocol-to-the-observable-macro">migration guide</a>
      is a great read on the difference.)
    </p>

    <h3>The rules of the road</h3>
    <ul>
      <li><b>Reads are free:</b> views read <code>model.visibleSeeds</code>, <code>model.quests</code>, etc. directly.</li>
      <li><b>Writes go through methods:</b> state arrays are <code>private(set)</code>, so views <em>can't</em> mutate them —
        they must call intent methods like <code>model.plantSeed(track:message:)</code> or <code>model.collect(seed)</code>.
        That keeps every mutation (and its side effects: persistence, toasts, quest refresh) in one place.</li>
      <li><b>Two-way bindings when it's genuinely a setting:</b> <code>SettingsView</code> uses
        <a href="https://developer.apple.com/documentation/swiftui/bindable"><code>@Bindable</code></a> to bind toggles straight
        to <code>model.settings.autoCollectEnabled</code> — appropriate because settings are user-owned values, not derived state.</li>
    </ul>

    <h3>Anatomy of an update: collecting a seed</h3>
    <p>This is the full one-way loop, from footsteps to pixels:</p>
    <ol class="steps">
      <li><div><b>CoreLocation delivers a fix.</b> <small><code>LocationService</code> (the GPS wrapper) updates its observable
        <code>currentCoordinate</code>. In Debug builds the walk simulator can feed the same property — nothing downstream can tell the difference.</small></div></li>
      <li><div><b>The map reacts.</b> <small><code>ExploreMapView</code> has
        <code>.onChange(of: model.location.currentCoordinate)</code> — it recenters the camera (if following) and calls
        <code>model.handleLocationChange(coordinate)</code>.</small></div></li>
      <li><div><b>AppModel decides.</b> <small>It refetches nearby seeds if you moved ≥ 60 m, then (if auto-collect is on)
        filters seeds within 50 m that aren't yours, expired, or already collected.</small></div></li>
      <li><div><b>The backend validates.</b> <small><code>backend.collect(seedID)</code> returns a
        <code>CollectResult</code> — <code>.collected</code>, <code>.ownSeed</code>, <code>.expired</code>, <code>.alreadyCollected</code>, or <code>.tooFar</code>.
        The server (or mock) is the authority, not the UI.</small></div></li>
      <li><div><b>State mutates in one place.</b> <small>On success, <code>AppModel</code> flips the seed's flags, bumps its pickup count,
        reloads the garden, refreshes quest progress, and shows a toast.</small></div></li>
      <li><div><b>SwiftUI re-renders precisely.</b> <small>The marker ring turns green on the map, the Garden list gains a row,
        the "Forager" quest bar advances, a glass toast drops in — all from one state change, no coordination code.</small></div></li>
    </ol>

    <h3>Persistence: small state, small tools</h3>
    <div class="tblwrap"><table>
      <tbody>
        <tr><th>What</th><th>Where</th><th>How</th></tr>
        <tr><td>User settings</td><td><a href="https://developer.apple.com/documentation/foundation/userdefaults">UserDefaults</a></td>
          <td>A <code>didSet</code> on <code>AppModel.settings</code> JSON-encodes the struct on every change — impossible to forget to save.</td></tr>
        <tr><td>Whole mock world</td><td>JSON file in Application Support</td>
          <td><code>MockBackend</code> encodes its <code>Database</code> struct after each mutation (atomic write).</td></tr>
        <tr><td>Odometer &amp; quest baselines</td><td>UserDefaults</td><td>Simple doubles/arrays keyed per week.</td></tr>
        <tr><td>Live data (optional)</td><td>Supabase (Postgres)</td><td>Via the PostgREST adapter — see <a href="#backends">Backends</a>.</td></tr>
      </tbody>
    </table></div>
<pre v-pre><code><span class="fname">State/AppModel.swift — settings persist themselves</span><span class="k">var</span> settings: <span class="t">Settings</span> {
    <span class="k">didSet</span> { <span class="f">persistSettings</span>() }   <span class="c">// JSON → UserDefaults, every change</span>
}</code></pre>

    <Callout warn icon="⚠️" title="A real gotcha we hit: @Observable and init">
      <p>The <code>@Observable</code> macro rewrites each stored property into a computed property backed by hidden storage.
      So <em>reading</em> <code>settings</code> inside <code>init()</code> counts as touching <code>self</code>, which Swift's
      <a href="https://docs.swift.org/swift-book/documentation/the-swift-programming-language/initialization/#Two-Phase-Initialization">two-phase initialization</a>
      forbids until <em>every</em> stored property has a value. The fix: decode into a local constant, assign it,
      and read the local — not the property — for the rest of <code>init</code>.</p>
    </Callout>

    <h3>Transient state: ToastCenter</h3>
    <p>
      Not everything belongs in durable state. <code>ToastCenter</code> is a tiny observable queue of
      floating messages (max 3 on screen, auto-dismiss after 3 s). Views never render errors themselves;
      services and <code>AppModel</code> call <code>toasts.show(…)</code> / <code>toasts.error(…)</code> and the
      glass capsules appear at the top of the screen via a single overlay in <code>RootView</code>.
    </p>
  </DocSection>
</template>
