# App Store Connect — everything to paste

Written 24 September 2026, against the code at that date. Each block below is
ready to copy into the App Store Connect field it is named after. Character
counts were checked against Apple's limits.

Order of work: **demo account → review seeds → screenshots → paste this →
submit.** The first three need your phone, the server and the Simulator; the
rest is typing.

---

## 1. App information

| Field | Value |
|---|---|
| Name (30) | `Meadow: Songs in Places` — 23. "Meadow" alone is almost certainly taken. |
| Subtitle (30) | `Find music left where you walk` — 30 |
| Primary category | Music |
| Secondary category | Social Networking |
| Price | Free. No in-app purchases. *(Changes for the paid-launch build: Meadow+ monthly $4.99 and yearly $35.99 with a 1-week free trial; see `PRICING.md` and `SHIPPING.md`.)* |
| Bundle ID | `com.dnadarevic.Meadow` |
| SKU | `meadow-ios` (anything unique; never shown) |
| Privacy Policy URL | `https://plantasong.com/privacy` |
| Support URL | `https://plantasong.com/resources` |
| Marketing URL | `https://plantasong.com` |
| Copyright | `2026 Denis Nadarevic` |

### Promotional text (170)

```
Songs are hiding in real places. Walk within 500 metres to find one, get within 50 metres to hear and collect it, then leave a song of your own for whoever comes next.
```

### Keywords (100)

Commas, no spaces. Words already in the name and subtitle are indexed anyway,
so they are left out.

```
music,walk,map,discover,nearby,playlist,explore,outdoors,hidden,local,neighborhood,treasure,hunt
```

### Description (4000)

```
A song, left in a real place, found by walking there.

Meadow turns your neighborhood into a music map. People plant songs at the places they love: a park bench, a corner café, the view at the top of a hill. You can't browse them from your sofa. You have to go there.

PLANT
Search for any song, pick it, and drop it right where you're standing. Add a short note if you like. Your seed stays there for a week for others to find.

DISCOVER
Walk. Seeds within 500 metres appear on your map as mysteries. Walk within 50 metres and the song reveals itself. Tap one to hear a 30-second preview, see who planted it and read their note.

COLLECT
Get within 50 metres and the song is yours. It joins your garden and stays there for good. Turn on auto-collect and Meadow picks up seeds as you walk past, even when the app is closed.

GROW
Seeds grow from sprout to bloom to tree as more people pick them up. Watch the songs you planted spread through your neighborhood.

TALK
Comment on seeds, like the ones you love, and post to the Meadow feed for your area. The feed names a neighborhood, never an exact spot, so the only way to find a seed is still to walk to it.

YOUR GARDEN
Every song you've collected and planted, in one place. Search, sort and filter by genre or growth stage. With Apple Music, save your finds straight to a playlist.

WEEKLY QUESTS AND STATS
Five quests a week to get you outside, plus stats on what you've planted, collected and how far you've walked.

SAFE BY DESIGN
Report any post, seed, comment or profile. Block or mute anyone. Your email is never shown to other people, and you can delete your account at any time.

Meadow plays 30-second previews. Open any song in Apple Music to hear the full track.

Meadow is free, with nothing to buy.
```

Never add to the listing: the word "beta", full-song playback, subscriptions,
or quest rewards. None of them exist in this build.

**What's New** is not shown for a first version. Skip it until 1.1.

---

## 2. App Privacy (the "nutrition label")

App Store Connect → App Privacy → Get Started. This matches
`Meadow/PrivacyInfo.xcprivacy`; if one changes, change the other.

**Do you or your third-party partners collect data from this app?** Yes.

| Category → type | Linked to user | Used for tracking | Purposes |
|---|---|---|---|
| Contact Info → Email Address | Yes | No | App Functionality |
| Contact Info → Name | Yes | No | App Functionality |
| Location → Precise Location | Yes | No | App Functionality |
| User Content → Photos or Videos | Yes | No | App Functionality |
| User Content → Other User Content | Yes | No | App Functionality |
| Identifiers → User ID | Yes | No | App Functionality, Analytics |
| Usage Data → Product Interaction | Yes | No | Analytics |

Everything else: **not collected**. That includes search history (song search
goes to Apple's catalogue, never Meadow's server), diagnostics, contacts,
browsing history and purchases.

Why each one, if asked:

- **Email** is the sign-in. **Name** is the display name on your profile.
- **Precise location**: seeds are stored at a coordinate, and discovery and
  auto-collect send your position to find seeds near you.
- **Photos**: profile pictures, banners and post photos.
- **Other user content**: seeds, notes, comments and posts.
- **Product interaction**: first-party analytics (screens opened, features
  used, permission outcomes, where sign-up stops). It can be switched off in
  Settings, carries no location or free text, and goes to Meadow's own server
  only. That is also why there is no App Tracking Transparency prompt. Each
  event stores the account id when signed in (hence **linked**, and why
  **User ID** lists Analytics), a per-launch session id, the event name, up to
  8 short enum or number properties, the app version and the iOS major
  version. Events sent before sign-in carry no account id. Kept 180 days,
  deleted with the account, readable only by the developer.

---

## 3. Age rating

Answer honestly and let Apple compute the rating; expect 13+ or so.

- **User-generated content**: Yes. People post notes, comments, photos and
  profiles that others see.
- **Messaging and chat**: No. There are public comments but no private
  messages.
- **Advertising**: No.
- **Gambling, contests, loot boxes**: No.
- **Unrestricted web access**: No.
- Every violence, sexual content, profanity, drug, horror and medical
  question: None.

---

## 4. EU Digital Services Act — trader status

App Store Connect asks whether you are a **trader**. Traders must publish an
address, phone number and email on the EU storefronts.

A free app from an individual, with no purchases and no business behind it,
is a reasonable fit for **"not a trader"**. That is a legal judgement, and
yours to make. If you would rather not make it, leave the EU storefronts off
under Pricing and Availability until you have the virtual address.

---

## 5. Demo account for the reviewer

Create it in the app, on your phone, like a real person would:

1. Sign up with an email you can read. If your provider supports
   plus-addressing (Gmail does), use `you+meadowreview@…` so it lands in your
   normal inbox.
2. Verify the email. **The reviewer cannot**, so this has to be done first.
3. Profile name `Meadow Review`, handle `meadowreview`.
4. Grant location. Plant nothing from this account. Its own seeds would go to
   its garden, not onto the map as something to find.
5. Sign out and back in once, to prove the password works.

Put the email and password in section 7 below and in App Store Connect →
App Review Information → Sign-in required.

---

## 6. Review seeds around Cupertino

Seeds show within 500 m, and App Review works in and around Cupertino.
`sheepjet/services/meadow/scripts/review-seeds.sql` plants 20 real songs at four
spots: Apple Park Visitor Center, Infinite Loop, Main Street Cupertino and
Memorial Park. That's 5 per spot, alternating between two of your accounts,
and they last 45 days.

It was tested against a fresh copy of all four migrations. All 20 went in,
each spot shows 5 within 150 m (all 5 revealed within 80 m, 1 collectable on arrival), the feed got its 20 planted posts, a wrong
handle aborts without writing anything, and the removal script takes them
all back out.

**Two planter accounts.** Your own, plus one more: a second email of yours,
or a friend who's happy to lend their name. Neither may be the demo account.

On the Mac mini, from the `sheepjet` checkout:

```sh
docker exec -i meadow-db psql -U meadow -d meadow \
  -v planter_a=YOURHANDLE -v planter_b=SECONDHANDLE \
  < services/meadow/scripts/review-seeds.sql
```

It prints `planted: 20`. After approval:

```sh
docker exec -i meadow-db psql -U meadow -d meadow \
  -v planter_a=YOURHANDLE -v planter_b=SECONDHANDLE \
  < services/meadow/scripts/review-seeds-remove.sql
```

The removal takes **every** seed those two accounts have within 5 km of
Cupertino, including anything planted there by hand. Nobody else's seeds are
touched.

---

## 7. App Review notes

App Store Connect → App Review Information → Notes (4000). Fill in the two
blanks.

```
Thank you for reviewing Meadow.

DEMO ACCOUNT
Email: ____________
Password: ____________
The account is verified and ready to use.

WHAT THE APP DOES
People plant songs (30-second previews from Apple's catalogue) at real places. Other people find them by walking there: a seed appears on the map within 500 metres, its song is revealed and it can be collected within 50 metres. Planting and collecting need Precise Location and a GPS fix accurate to 50 metres, so a seed is never planted or collected kilometres from the real spot.

FINDING SEEDS DURING REVIEW
Because seeds only appear near where you are, we planted real seeds at four places in Cupertino:
- Apple Park Visitor Center, 10600 N Tantau Ave
- Infinite Loop
- Main Street Cupertino
- Cupertino Memorial Park
If you are not near one of these, Profile → gear icon → Help → "How Meadow works" plays an interactive tour of the whole loop (plant, discover, collect) with sample content and no location needed. The same tour is offered on the first screen before sign-up.

SIGN-IN
Email and password, or Sign in with Apple. Both are available on the sign-up and log-in screens.

LOCATION
Location is optional to continue sign-up, but the map, planting and collecting need it. If Precise Location is turned off, the app asks for it before planting. "While Using" permission powers the map and discovery. "Always" is optional and requested separately afterwards. It is used for one feature: automatically collecting seeds you walk past while the app is closed. It can be turned off in Settings → Auto-collect nearby seeds. Location is never shown to other people as coordinates; the social feed names only a neighborhood or city.

USER-GENERATED CONTENT (Guideline 1.2)
- Sign-up requires agreeing to the Terms of Use, which prohibit objectionable content and abusive behaviour.
- Every post, seed, comment and profile has a ••• menu to Report, Mute or Block. Reported and blocked content is removed from the reporter's view immediately, and filtered on the server.
- Blocked and muted accounts are managed in Settings → Safety, which also has a safety contact email (support@plantasong.com).
- Reports are reviewed within 24 hours, and offending content and accounts are removed.

ACCOUNT DELETION
Profile → gear icon → Account → Delete account. It permanently deletes the account, its content and its uploaded photos from the server. For accounts created with Sign in with Apple, the app asks Apple to confirm, and the server revokes the Sign in with Apple token.

MUSIC
Playback is 30-second previews from the iTunes Search API. Every track links to Apple Music for the full song. Apple Music (MusicKit) is optional and only used to save collected songs to the user's own playlist.

PURCHASES
None. The app is free and has no in-app purchases or subscriptions.
```

**The 24-hour line is a promise.** New reports are emailed to you every 15
minutes (set `MODERATION_EMAIL` in the server's `.env`), and
`services/meadow/scripts/moderate.sh` lists, removes and bans. See
`services/meadow/MODERATION.md` in sheepjet.

---

## 7b. TestFlight external beta

External testers need one **Beta App Review** per version (usually under a
day). App Store Connect → TestFlight → your build → Test Information:

- **Beta App Description:**
  ```
  Meadow lets you leave songs at real places for strangers to find. Plant a song where you stand, walk to find songs others left nearby, and keep the ones you collect in your garden.
  ```
- **What to Test:**
  ```
  Sign up (email or Sign in with Apple), take the tour, and plant your first song. Then walk: seeds appear within 500 m and reveal and can be collected within 50 m. Tell us anything confusing, slow or broken with the screenshot feedback button.
  ```
- **Feedback email:** support@plantasong.com
- **Privacy policy URL:** the `/privacy` page on the auth host
- **Sign-in information:** the demo account from section 5
- **Review notes:** paste section 7

Start with **internal testing** (up to 100 people on your App Store Connect
team, no review). Add **external groups** once the internal week is clean;
a **public link** with a tester cap is the easiest way to invite strangers.

---
## 8. Screenshots

Required: **6.9-inch iPhone**, 1320 × 2868 portrait. Apple scales these for
every smaller iPhone. 3 minimum, 10 maximum; 5 is plenty.

Take them in the Simulator against the **real server**, standing at the review
seeds. That way every screenshot shows real content, not the debug demo world.

```sh
# 1. Boot an iPhone 17 Pro Max simulator and run a Release build on it from Xcode
#    (Product → Scheme → Edit Scheme → Run → Build Configuration → Release).
# 2. Stand at Apple Park Visitor Center:
xcrun simctl location booted set 37.3325,-122.0054
# 3. For each shot, set the screen up, then:
xcrun simctl io booted screenshot ~/Desktop/meadow-1-map.png
```

Sign in with your own account, not the demo account; your garden will have
more in it.

| # | Screen | Caption idea |
|---|---|---|
| 1 | Explore map with seeds around you | Songs, left in real places |
| 2 | A seed open: artwork, note, planter, comments | Walk close to hear it |
| 3 | Garden, Collected list | Keep every song you find |
| 4 | Meadow feed for Cupertino | See what your neighborhood is playing |
| 5 | The tour's collect step, or your stats | Leave one for the next person |

Captions are optional. Plain screenshots are accepted, and adding text needs a
design tool.
