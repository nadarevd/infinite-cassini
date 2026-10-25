# App Review notes for Meadow 1.0

Verified against release/1.0 (138b26e) on 24 October 2026. Paste the block into App Store Connect > App Review Information > Notes (2846 chars, limit 4000). The demo email and password are not in the repo: the owner fills them in ASC Sign-in fields, never here.

```
Thank you for reviewing Meadow. Meadow lets people leave a song at a real place, and lets others find it by walking there.

DEMO ACCOUNT
Handle @appreview. Email: [DEMO EMAIL] Password: [DEMO PASSWORD]
It is a free account. Meadow+ can be bought on it with a sandbox Apple Account.

MEADOW+ (AUTO-RENEWABLE SUBSCRIPTION)
Meadow+ Yearly ($35.99/year, 1-week free trial) and Meadow+ Monthly ($4.99/month). Paywall: Profile tab > gear icon (Settings) > Meadow+ > See Meadow+. From 4 November it also appears when a free account runs out of seeds to plant. Restore Purchases is on the Settings > Meadow+ screen and on the paywall, with Terms of Use and Privacy links. During review, sandbox purchases unlock Meadow+ on any account.

SEEING IT WORK WITHOUT WALKING
We planted real seeds around Apple Park (the ring near 37.3349,-122.0090 and the Visitor Center), Infinite Loop, Main Street Cupertino and Memorial Park. Seeds within 500 m show as a question mark; within 50 m the song is revealed and Collect works. Elsewhere:
1. Settings > Help & about > How Meadow works plays a tour of plant, discover and collect with sample content and no location.
2. The compass button on the Explore map points to the nearest seed at any distance.

LOCATION
"While Using" powers the map, planting and collecting. "Always" is optional and only used for auto-collect (Settings > Planting & collecting). Other users never see coordinates.

SERVER-DELIVERED CONTENT (2.3.1, 2.5.2)
Nameplate art and the nameplate and quest catalogs come from our server as data only: shapes, colours, path data and animation parameters drawn by the renderer in this build. No code is downloaded or run. Every nameplate also ships in the app. The server can add or remove items in these catalogs; it cannot add features.

SOCIAL QUESTS
Quests (trophy button on Explore, or Profile) include "Visit Meadow on X" and "Visit the Meadow Discord". Each only opens Meadow's page and grants a small XP reward for opening it. Nothing asks the user to follow or join, and nothing checks it.

NOTIFICATIONS
Similar notifications that arrive close together (for example several likes on one seed within an hour) are grouped into one row in the inbox and on the lock screen.

MUSIC
Song previews and artwork come from Apple, with Open in Apple Music on every seed. MusicKit is optional (playlist import and export, queueing in the Music app, auto-plant); full playback there needs the user's own Apple Music subscription, otherwise 30-second previews play. Meadow hosts no audio.

ACCOUNT DELETION
Settings > Account > Delete account. This deletes the account and its content and revokes the Sign in with Apple token.

USER-GENERATED CONTENT
Every seed, post, comment and profile has a "..." menu to Report, Mute or Block. Slurs are filtered before posting. Reports are reviewed within 24 hours.
```
