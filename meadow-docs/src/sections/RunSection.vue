<script setup>
import DocSection from '../components/DocSection.vue'
import Callout from '../components/Callout.vue'
</script>

<template>
  <DocSection id="run" title="Run it on your iPhone" kicker="Free Apple ID — no paid account needed">
    <p><b>Requirements:</b> Xcode 26+ on macOS, an iPhone on iOS 26+, a USB cable (first run), and any free Apple ID.</p>
    <ol class="steps">
      <li><div><b>Open the project.</b> <small>Double-click <code>Meadow.xcodeproj</code>.</small></div></li>
      <li><div><b>Set your signing team.</b> <small>Select the <em>Meadow</em> target → Signing &amp; Capabilities → Team → your
        <em>Personal Team</em>. (Add your Apple ID first under Xcode → Settings → Accounts if it's not there.)
        If the bundle ID collides, change <code>com.dnadarevic.Meadow</code> to anything unique.</small></div></li>
      <li><div><b>Pick your iPhone as the destination.</b> <small>Plug it in, choose it in the device picker next to the scheme,
        and enable Developer Mode on the phone if prompted (Settings → Privacy &amp; Security → Developer Mode, then reboot).</small></div></li>
      <li><div><b>Hit Run (⌘R).</b> <small>Xcode builds, installs, and launches Meadow.</small></div></li>
      <li><div><b>Trust your certificate (first launch only).</b> <small>On the phone: Settings → General → VPN &amp; Device
        Management → your Apple ID → Trust.</small></div></li>
      <li><div><b>Allow location + walk around.</b> <small>Onboard, grant when-in-use location, and the demo world plants itself
        around your first GPS fix — wherever you live, not just Toronto.</small></div></li>
    </ol>

    <Callout icon="⏳" title="Free-account fine print">
      Builds signed with a free Apple ID expire after <b>7 days</b> — the app just stops opening. Plug in and hit Run again to
      re-install; your data survives (it lives in the app container). Details:
      <a href="https://developer.apple.com/support/compare-memberships/">Choosing a membership</a> ·
      <a href="https://developer.apple.com/documentation/xcode/running-your-app-in-simulator-or-on-a-device">Running your app on a device</a>.
    </Callout>

    <h3>Testing without walking</h3>
    <ul>
      <li><b>Simulate walk:</b> Explore map → leaf button → <em>Simulate walk</em> (Debug builds). The blue dot wanders at jogging
        speed and every system — discovery, auto-collect, quests, odometer — reacts as if you were outside.</li>
      <li><b>Re-scatter demo seeds:</b> Settings → Developer → "Re-scatter demo seeds around me" — useful after traveling or when demo seeds expire.</li>
      <li><b>Reset all data:</b> Settings → Developer → wipes the world and restarts onboarding.</li>
      <li><b>Xcode Simulator works too:</b> use Features → Location → City Run to feed fake GPS, or just use the in-app simulator.</li>
    </ul>
  </DocSection>
</template>
