<script setup>
import DocSection from '../components/DocSection.vue'
</script>

<template>
  <DocSection id="map" title="Map &amp; location" kicker="MapKit for SwiftUI · CoreLocation · a walk simulator">
    <h3>The Explore map</h3>
    <p>
      Built entirely with <a href="https://developer.apple.com/documentation/mapkit/mapkit-for-swiftui">MapKit for SwiftUI</a>
      — no <code>UIViewRepresentable</code> bridging:
    </p>
    <ul>
      <li><b>Custom annotations:</b> each seed is an <code>Annotation</code> hosting <code>SeedMarkerView</code> — album art
        in a growth-colored ring with a stem, sized 40→52 pt as the seed grows. Your collected seeds get a green ring + checkmark.</li>
      <li><b>Discovery radius:</b> a <code>MapCircle</code> at 200 m, softly tinted, so the game boundary is always visible.</li>
      <li><b>The user dot:</b> a custom pulsing blue dot (<code>UserDotView</code>) rather than the system indicator, so the
        simulator can drive it too.</li>
      <li><b>Camera follow with manual-pan detection:</b> the camera tracks you while <code>isFollowing</code> is true.
        <code>onMapCameraChange</code> measures how far the camera center has drifted from your position — drift &gt; 40 m means
        <em>you</em> panned, so following turns off until you tap Recenter. Small trick, big feel.</li>
      <li><b>Genre filter:</b> a menu in the top bar sets <code>activeGenreFilter</code>; the map renders
        <code>model.visibleSeeds</code>, a computed property that filters <code>nearbySeeds</code>. Session-only by design.</li>
    </ul>

    <h3>LocationService: one answer to "where am I?"</h3>
    <p>
      Wraps <a href="https://developer.apple.com/documentation/corelocation/cllocationmanager">CLLocationManager</a>
      with when-in-use permission, best accuracy, and a 5 m distance filter. Delegate callbacks arrive on a
      background thread, so they hop to the main actor before touching observable state. Two extras:
    </p>
    <ul>
      <li><b>A session odometer</b> for quests and stats: accumulates real movement, persists across launches,
        and ignores deltas &lt; 2 m (GPS jitter) or &gt; 120 m (you got on a bus).</li>
      <li><b>A walk simulator</b> (Debug builds): a timer moves a fake coordinate ~2 m every 0.25 s toward random
        targets 250–450 m away. Because everything downstream reads <code>currentCoordinate</code> — which returns the
        simulated position while active — discovery, auto-collect, refetch, quests, and the odometer all react
        exactly as if you were outside. Testing a walking game from a couch, solved.</li>
    </ul>

    <h3>Movement policy (in AppModel)</h3>
    <div class="tblwrap"><table>
      <tbody>
        <tr><th>Event</th><th>Rule</th><th>Why</th></tr>
        <tr><td>First GPS fix</td><td>Bootstrap the demo world around it</td><td>Seeds spawn near <em>you</em>, not a hardcoded city</td></tr>
        <tr><td>No fix after 6 s</td><td>Bootstrap around a Toronto fallback anchor</td><td>Simulator / permission-denied still works</td></tr>
        <tr><td>Moved ≥ 60 m</td><td>Refetch nearby seeds</td><td>Fresh world without hammering the backend</td></tr>
        <tr><td>Within 25 m of a seed</td><td>Auto-collect (if enabled)</td><td>The Pokémon-Go moment — the phone buzzes as you walk</td></tr>
      </tbody>
    </table></div>
  </DocSection>
</template>
