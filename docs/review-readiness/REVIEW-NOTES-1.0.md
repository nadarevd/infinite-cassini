# Meadow 1.0 App Review notes

As saved in App Store Connect on 2026-10-25 (App Review Information > Notes). The demo login lives in the Sign-In fields and in the git-ignored infinite-cassini/.env.social, never here.

```
Thank you for reviewing Meadow. Meadow lets people leave a song at a real place, and lets others find it by walking there.

DEMO ACCOUNT
Email and password: in the Sign-In Information fields above (@appreview). It is a free account.

PURCHASES
Meadow+ auto-renewing subscription: monthly ($4.99, no trial) and yearly ($35.99, 1-week free trial). To test: Profile > gear icon (Settings) > Membership > See Meadow+. During review, sandbox purchases unlock Meadow+ on any account. Accounts created before 4 Nov 2026 are complimentary Founding members (so they never see the paywall) and free-tier limits begin that day; please use the demo account to test purchase. Restore Purchases is on the Membership screen and the paywall; Terms and Privacy links are on the paywall and in Settings > Legal.

SEEING IT WORK FROM ANYWHERE
We planted real seeds at Apple Park (around 37.3349,-122.0090 and the Visitor Center), Infinite Loop, Main Street Cupertino and Memorial Park. Elsewhere:
1. Settings > Help & about > How Meadow works plays an interactive tour with sample content and no location.
2. The compass button on the Explore map points to the nearest seed at any distance.

FEATURES
- Explore (tab 1): seeds within 500 m show as a question mark; within 50 m the song, note and planter are revealed and Collect works.
- Plant: + button > search a song > optional note > Plant, at your current spot (needs Precise Location).
- Auto-collect (Explore map button, or Settings > Planting & collecting) uses "Always" location. Auto-plant (tools button on Explore) plants the Apple Music song you are playing; off by default.
- Garden (tab 2), Feed (tab 3), Profile (tab 4). Quests and levels: trophy button on Explore.

SERVER-DELIVERED CONTENT (2.3.1, 2.5.2)
Nameplate art and the nameplate and quest catalogs come from our server as data only (shapes, colours, path data, animation parameters) drawn by the renderer in this build. No code is downloaded or run, and the server cannot add features. A paid-launch date on the server sets when free-tier limits begin.

SOCIAL QUESTS
"Visit Meadow on X" and "Visit the Meadow Discord" only open Meadow's page and give a small XP reward for opening it. Nothing asks the user to follow or join, and nothing checks it.

NOTIFICATIONS
Similar notifications close together (for example several likes on one seed within an hour) are grouped into one row.

WHY AN ACCOUNT IS REQUIRED
Planting, collecting, the garden, profiles and social features belong to an account. Before signing in, a person sees a short preview tour. Sign in with Apple or email and password. No review prompts.

LOCATION
"While Using" powers the map, planting and collecting. "Always" is optional, only for auto-collect, and can be turned off. Other users never see coordinates.

USER-GENERATED CONTENT (1.2)
Every seed, post, comment and profile has a "..." menu to Report, Mute or Block. Blocking is mutual. Slurs are filtered before posting. Reports are resolved within 24 hours.

ACCOUNT DELETION
Settings > Account > Delete account deletes the account, its content and photos, and revokes the Sign in with Apple token.

MUSIC (5.2.1)
Previews and artwork come from Apple, with a link to the full song in Apple Music. Meadow hosts no audio. MusicKit is optional and needs the user's own Apple Music subscription.
```
