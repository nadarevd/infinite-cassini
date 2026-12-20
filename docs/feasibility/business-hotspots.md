# Feasibility: Business Hotspots ("the cafe picks up your seed")

Date: 2026-12-19. Research only; nothing in the app was changed.

## Bottom line

Do not build "seeds play in the cafe through the cafe's Apple Music". The API side mostly works, but the licensing does not. Apple Music is a personal service, and playing it in a cafe is generally not licensed public performance in Canada or the US. A Meadow feature built around that would push businesses into breaking the rules. Build **Claimed Hotspots** instead: a verified business claims its place, gets a QR stand, and gets a public "Planted here" playlist and board. Customers listen on their own phones, and the owner pins and curates. If a cafe wants seeds on its speakers, the safe route is a licensed B2B provider (Soundtrack), and that comes later.

## 1. Technical feasibility

**What the Apple Music API allows (checked against Apple docs and developer forums):**

- **Adding tracks to a library playlist: yes.** `POST /v1/me/library/playlists/{id}/tracks` needs a developer token plus the business's Music User Token. Tracks are appended to the end, and they can take a while to show up in the library ([Apple docs](https://developer.apple.com/documentation/applemusicapi/add-tracks-to-a-library-playlist), [create playlist](https://developer.apple.com/documentation/applemusicapi/create-a-new-library-playlist)).
- **Removing or reordering tracks: no public endpoint.** Developers have asked for DELETE/PUT for years, and the workarounds use private hosts ([forum 107807](https://developer.apple.com/forums/thread/107807), [forum 805461](https://developer.apple.com/forums/thread/805461), [forum 707609](https://developer.apple.com/forums/thread/707609)). So moderation has to happen **before** a track is added. A bad track can only be removed by the owner, by hand, in the Music app.
- **Another device's live queue: not possible from a server.** MusicKit's `ApplicationMusicPlayer` / `SystemMusicPlayer` only controls playback on the device it runs on (Meadow already uses this in `Services/SystemMusicQueue.swift` and `SystemMusicNowPlaying.swift`). For a "queue" version, the cafe's own iPad or iPhone would have to keep Meadow open in the foreground and poll our backend. That is fragile, and it is the licensing problem again.
- **Token lifetime.** Developer tokens are JWTs that last at most 6 months. Music User Tokens have no published expiry, but they stop working when the user changes their password, revokes access, or lets the subscription lapse. A sync job would need to detect 401/403 responses and ask the owner to sign in again. *Needs checking during a spike.*
- **Does the business need the Meadow app?** For playlist sync, only once: the owner signs in on any Apple device or through MusicKit JS on the web, and we store the user token server side. For queue playback, yes, it would need to run all the time on a device in the shop.
- **Storefronts.** Catalog IDs are specific to each storefront. A song planted from a US storefront may not exist in the cafe's `ca` storefront. Before adding a track, we would look it up in the business's storefront (match by ISRC) and skip it if it isn't there. `AppleMusicCatalog.swift` already handles catalog lookups.

**What Meadow would need to build:**

- A `business` account type tied to a place (`PlaceResolver.swift` already resolves places for seeds).
- Claiming and verification: a call or email to the listed Google/Apple Maps phone or website, or a mailed or hand-delivered QR code with a one-time claim code. Manual approval by the owner at first.
- A house playlist sync worker in the backend (a Postgres queue table plus a cron job): planted seed at a claimed place, then moderation, then a storefront match, then add.
- Moderation: an explicit filter (the catalog `contentRating`), an approval queue the business sees with approve-all as an option, per-user and per-place rate limits (for example 3 per user per day), artist and track blocklists for each business, and abuse handling. Pranksters can only plant while they are physically there, which already helps, but a spoofed location is possible, so the rate limits and the approval queue matter more.

## 2. Legal and licensing (the blocker)

**Fairly certain:**
- Apple's Media Services Terms license Apple Music content for personal, non-commercial use. B2B music vendors and business guides agree that Spotify and Apple Music cannot legally be used as background music in a business ([Soundsuit](https://soundsuit.fm/background-music-for-business-can-i-use-spotify-apple-pandora/), [CloudCover](https://cloudcovermusic.com/music-licensing-guide/is-it-illegal/)). Read [Apple's terms](https://www.apple.com/legal/internet-services/itunes/) directly. Note that the sources above are vendors with an interest in this answer.
- In Canada, background music in a business is a public performance. It needs a SOCAN licence (Tariff 15.A, for the songs) and a Re:Sound licence (Tariff 3.B, for the recordings), sold together through Entandem ([CFIB](https://www.cfib-fcei.ca/en/tools-resources/playing-music-business-licence), [DLA Piper](https://www.dlapiper.com/en/insights/publications/2024/01/music-licensing-in-canada), [SOCAN](https://socan.com/music-licensees/)). Even with those licences, playing from a consumer streaming account remains a breach of that service's terms.
- Licensed business services: **Soundtrack (Soundtrack Your Brand)**, which covers Canadian licences, has 125M+ tracks, and offers a free API for display, control, and monitoring apps that still needs confirming ([App Store](https://apps.apple.com/us/app/soundtrack-music-for-business/id1114799709), [directory summary](https://freedom251.com/apps/soundtrack-your-brand/)). Also **Stingray Business** in Canada ([Stingray](https://business.stingray.com/background-music)), **CloudCover Music** and **Rockbot**, both mainly US (Rockbot is built around customer song requests), **Soundsuit**, and **Mood Media**. I did not confirm a public API for any of them except Soundtrack.

**Needs a lawyer:**
- Whether Meadow could be **contributorily liable** for a feature whose main purpose is to fill a cafe's speakers from a personal Apple Music account. I'd treat that as a real risk. It could also be grounds for App Review rejection or for Apple revoking MusicKit access.
- Whether a public Apple Music playlist named after a business counts as commercial use. Probably fine as a fan playlist, but get this checked.

**Ways to reshape the feature so Meadow is not encouraging unlicensed playback:**
1. **Public "Planted at Cafe X" playlist** that customers follow and play on their own phones. The cafe owns and curates it, and nothing plays in the shop. *Recommended.*
2. **Pin and curate:** the owner pins a "house seed" that visitors collect, like a staff pick. This needs no music account at all.
3. **"Now planted here" display board:** a web page on a TV or tablet showing artwork, song title, and the planter's handle, with no audio.
4. **Licensed B2B integration (later):** push approved seeds into the cafe's Soundtrack schedule if their API allows it. This is the only legitimate way seeds play on the cafe's speakers.

## 3. Making it good for businesses and for Meadow

- **Claimed place page:** name, photo, hours link, the house seed, recent plantings, and an "Open in Maps" button.
- **Featured hotspot on the map:** a distinct pin, a seasonal halo, and the count of seeds planted this week. The value for the cafe is foot traffic from people walking over to collect.
- **QR stand flow:** scan a universal link at `meadow.app/h/<place>`. If Meadow is installed, it opens straight to "Plant here" with the location pre-confirmed. If not, it goes to the App Store or an **App Clip**. An App Clip (15 MB limit for this use) could preview the house seed and let someone collect it with no install. That is the ideal "aha" moment, but it is extra work, so do it in version 2 ([App Clips](https://developer.apple.com/app-clips/)).
- **Owner analytics** (a weekly email or a page on meadow-dash): scans, plants, collects, new users from this place, and top songs. No individual data about visitors.
- **For Meadow:** every stand is a physical acquisition channel, and claimed places fill the map in neighbourhoods where it is empty.

## 4. Revenue (short)

- **Stands:** printed acrylic or wood QR stands cost roughly CA$15 to 40 to make in small runs. Give them free to pilot cafes, and later sell kits for CA$40 to 80.
- **Business tier:** comparable tools charge about US$10 to 40 a month (Rockbot and Soundtrack charge per zone; Google and Yelp-style upsells are in the same range). A CA$10 to 20/month "Hotspot Pro" with analytics, multiple pins, and a board is plausible.
- **Sponsored hotspots:** paid map placement. Wait until there is real density of users, and label it clearly as sponsored.
- **App Store rules:** guideline 3.1.3(e) lets physical goods (stands) be sold outside in-app purchase. Guideline 3.1.3(c) allows enterprise or B2B services sold to organizations to be sold outside IAP, and a business subscription bought on the web for use mainly outside the consumer app fits that best. If business features are unlocked inside the consumer app, Apple may require IAP, so check the wording for that case ([App Review Guidelines 3.1.3](https://developer.apple.com/app-store/review/guidelines/#other-purchase-methods)).

## 5. Recommended first version

**Version 1 "Claimed Hotspot" (about 3 to 4 weeks for one developer):**
- Week 1: a `businesses` table, manual claim and verify (we approve by hand), a hotspot flag on places, and the map pin style.
- Week 2: universal link plus the QR "plant here" deep link, the claimed place page, and the house seed pin.
- Week 3: an optional "Planted at X" public Apple Music playlist synced with the owner's token, with tracks added only after the owner approves them in a simple queue on the web dash. Include the explicit filter and per-user rate limits.
- Week 4: the weekly analytics email, stand design and print, and an onboarding script.
- Skip for now: queue playback, App Clip, payments, and the Soundtrack integration.

**What to test with 2 or 3 friendly cafes over 4 to 6 weeks:** QR scans per week, how many scans become installs and plants, whether planters come back to collect, whether owners actually look at the approval queue (if not, auto-approve with a blocklist), whether owners care about the playlist or only the foot traffic, and how many bad plantings get through.

**Open questions:**
1. A lawyer's view on Apple Music terms and contributory liability, including whether the public-playlist version is clean.
2. Does Soundtrack's API allow adding tracks to a schedule, or only control and display? Ask their developer team.
3. How long Music User Tokens actually last in production.
4. Verification standard: is a phone call enough, or should a mailed code be required?
5. Do owners want approve-each-song, or set-and-forget with a blocklist?
6. Whether hotspots should count toward quests or Meadow+ perks, without putting core collecting behind the paywall.
