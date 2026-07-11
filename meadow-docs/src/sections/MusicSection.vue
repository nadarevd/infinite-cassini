<script setup>
import DocSection from '../components/DocSection.vue'
import Callout from '../components/Callout.vue'
import Pill from '../components/Pill.vue'
</script>

<template>
  <DocSection id="music" title="Music &amp; Apple Music" kicker="Free today, MusicKit tomorrow, Spotify eventually">
    <h3>Why the free catalog is the default</h3>
    <p>
      Spotify's API lockdown killed the original sound-seed approach, so Meadow defaults to the public
      <a href="https://performance-partners.apple.com/search-api">iTunes Search API</a>:
      <b>no API key, no OAuth, no entitlements</b> — and the artwork and 30-second preview clips are the
      exact same CDN assets Apple Music uses. <code>ITunesCatalog</code> is ~60 lines of plain
      <code>URLSession</code> + <code>Codable</code>.
    </p>
    <div class="tblwrap"><table>
      <tbody>
        <tr><th>Provider</th><th>Adapter</th><th>Status</th><th>Needs</th></tr>
        <tr><td>Preview Catalog (iTunes)</td><td><code>ITunesCatalog</code></td><td><Pill status="on">Active</Pill></td><td>Nothing</td></tr>
        <tr><td>Apple Music</td><td><code>AppleMusicCatalog</code></td><td><Pill status="doze">Dormant</Pill></td><td>Paid dev program + MusicKit service + subscription</td></tr>
        <tr><td>Spotify</td><td>—</td><td><Pill status="plan">Planned</Pill></td><td>One adapter; payloads already compatible</td></tr>
        <tr><td>YouTube Music</td><td>—</td><td><Pill status="plan">Planned</Pill></td><td>One adapter; payloads already compatible</td></tr>
      </tbody>
    </table></div>

    <h3>Playing previews</h3>
    <p>
      <code>PreviewPlayer</code> wraps <a href="https://developer.apple.com/documentation/avfoundation/avplayer">AVPlayer</a>:
      it activates the shared <a href="https://developer.apple.com/documentation/avfaudio/avaudiosession">audio session</a>
      for playback, observes the item's did-play-to-end notification to reset the play button, and exposes
      <code>nowPlaying</code>/<code>isPlaying</code> as observable state. Because previews are plain HTTPS audio files,
      <b>no music subscription is required</b> — this works for every provider. The persistent mini-player
      under the tab bar is a <a href="https://developer.apple.com/documentation/swiftui/view/tabviewbottomaccessory(content:)"><code>tabViewBottomAccessory</code></a> (iOS 26).
    </p>

    <h3>The Apple Music upgrade path</h3>
    <p>
      <code>AppleMusicCatalog</code> is fully written against
      <a href="https://developer.apple.com/documentation/musickit">MusicKit</a>: it requests
      <a href="https://developer.apple.com/documentation/musickit/musicauthorization">authorization</a>, runs a
      <code>MusicCatalogSearchRequest</code>, and maps <code>Song</code> → <code>MusicTrack</code>. It's dormant only because
      MusicKit requires the paid Apple Developer Program. To flip it on:
    </p>
    <ol class="steps">
      <li><div><b>Join the Apple Developer Program</b> <small>($99/year) at developer.apple.com.</small></div></li>
      <li><div><b>Enable the MusicKit app service.</b> <small>Certificates, Identifiers &amp; Profiles → Identifiers → your bundle ID → App Services → MusicKit.</small></div></li>
      <li><div><b>Switch providers in-app.</b> <small>Settings → Music provider → Apple Music. Zero code changes — the factory does the rest.</small></div></li>
    </ol>

    <Callout icon="🎵" title="The clever bit: shared track IDs">
      iTunes Search <code>trackId</code>s <em>are</em> Apple Music catalog IDs. So seeds collected with the free
      catalog can still be exported to a real Apple Music playlist later — the IDs line up perfectly.
    </Callout>

    <h3>Playlist export</h3>
    <p>
      Garden → Collected → <b>Export playlist</b> runs <code>AppleMusicPlaylistExporter</code>: it resolves each
      collected track by ID via <code>MusicCatalogResourceRequest</code>, skips any that no longer exist, and creates
      a named playlist through <a href="https://developer.apple.com/documentation/musickit/musiclibrary"><code>MusicLibrary.shared.createPlaylist</code></a>
      (“Meadow — Seeds Jul 11”). Like search, it's dormant until MusicKit is enabled, and reports exactly
      how many songs were added vs. skipped.
    </p>

    <h3>Search UX details worth stealing</h3>
    <ul>
      <li><b>Debounced search:</b> <code>MusicSearchSheet</code> cancels the previous <code>Task</code> and sleeps 350 ms before hitting the API — one request per pause in typing, not per keystroke.</li>
      <li><b>Taste-aware ranking:</b> results are stably re-sorted toward your ordered genre priorities from Settings.</li>
      <li><b>Inline previews:</b> every result row has a play button wired to the shared <code>PreviewPlayer</code>.</li>
    </ul>
  </DocSection>
</template>
