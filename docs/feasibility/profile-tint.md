# Profile background tint: feasibility

## 1. Bottom line

Feasible, and a good fit. Let a person pick one of about eight preset tints for their profile. The tint is a wash over the system background, never a colour of its own, so text stays readable. The contrast rule already exists in `PillTint`, and it can be reused. Other people see the tint too, which needs one new column on the server: `profiles.profile_tint`, written only through an RPC that checks the value against a fixed list. Ship it to everyone. Making it a Meadow+ perk is possible, but the free version is what makes profiles feel personal. Estimate: 1.5 to 2.5 days app side, half a day server side.

## 2. Where the profile background is drawn today

Neither screen paints a background of its own. The profile's `ScrollView` sits on whatever its container gives it:

- **Full page** (Feed, follow lists, search, your own Profile tab): the NavigationStack's opaque system background. Near-black in dark mode, white in light mode.
  - `PublicProfileView.swift:28` (the ScrollView)
  - `MyProfileView.swift:26`
- **Sheet** (Explore's notification panel, the player's planter link): the system sheet. It is Liquid Glass at a partial detent and opaque at the large one.
  - The panel is presented at `ExploreMapView.swift:367`.
  - The profile is pushed inside it at `NotificationInboxView.swift` (navigationDestination).
- **Opaque pieces that would need to follow the tint:**
  - the sticky tab strip's fill, `ProfileActivityView.swift`, `ProfileStickyTabBar.fill`. This is now translucent at partial detents.
  - the avatar's 4 pt ring, `Color(.systemBackground)` at `PublicProfileView.swift:254`.
  - the compact bar that appears once the name scrolls away, `Views/Profile/ProfileCompactBar.swift`.

So the tint is one background layer behind the ScrollView in both profile views, plus those three pieces reading the same colour. On a page it is drawn over the system background. In a sheet it is a translucent wash on the glass, the same way the tab strip now behaves at partial detents.

## 3. How others see it

The tint has to travel with the profile, so it needs a server field.

**Server, in sheepjet (read only, nothing changed):**
- Add a migration in `services/meadow/sql/` that adds `profiles.profile_tint text null`, where null means no tint.
- Add a check constraint against the preset ids, or a small `profile_tint_catalog` table like `nameplate_catalog` in `051_nameplates.sql`.
- Writes go through a `set_profile_tint(tint text)` RPC, as `equip_nameplate` does, so nobody can store an arbitrary colour.
- Add the column to whatever profile view or RPC the app reads.
- Add a `sql-tests` check pair, in the same style as `051_nameplates_checks.sql`.

**App:**
- `UserProfile` gains `profileTint: ProfileTint?`, decoded tolerantly like `nameplateID`.
- `PostgRESTBackend` maps `profile_tint`.
- `MockBackend` gives demo people a few tints.

Older app versions ignore the column, so there is no compatibility risk.

## 4. Picker

**Recommended: preset swatches.** A row of 8 circles in Edit Profile, below the banner, plus "None". Each preset is a hue tuned once by eye: sage, moss, teal, sky, lilac, rose, clay, sand. Presets can be curated so they read well over both appearances, look good next to Meadow's greens and the gold of Plus, and are easy to moderate and store as ids.

**Not recommended: a hue slider.** It is more expressive, but most of the wheel produces muddy or neon results once clamped for contrast, people fiddle more, and the server would have to validate a number instead of an id.

## 5. Contrast in dark mode

Use the `PillTint` approach (`Views/Player/PillTint.swift`): composite the tint over an estimate of the background, then lower the tint's strength until primary text clears 7:1 (WCAG AAA). That keeps secondary text and icons readable.

Over a dark background a tint can be strong, because white text survives most mid and dark hues. Pale presets therefore get mixed darker in dark mode, while in light mode the same preset is used lighter and with less strength. Store one id and work out the actual colour on the device for the current appearance, so a profile never looks wrong when the person viewing it uses the other mode.

Text colours do not change: the system's primary and secondary labels stay as they are, and the tint is clamped to keep them legible. A unit test can sweep every preset in both appearances, as `PillTintTests` does.

## 6. Banner, nameplates and Meadow+

- **Banner.** The banner photo stays as it is, drawn above the tint. With no banner, `Theme.profilePlaceholder` could take the tint's hue, so a profile without a photo still looks chosen. Optionally, a soft gradient from the banner's bottom edge into the tint would smooth the seam (the cover palette code in `ArtworkPalette` could pick a default from the banner, but presets are simpler).
- **Nameplates** (`nameplate_id`) decorate the name in rows and lists, not the profile background, so they do not clash directly. A few nameplates are themed (wood and gold), so check them next to warm tints. A nameplate could optionally suggest a matching tint.
- **Meadow+.** It fits as a perk, perhaps 3 tints free and all 8 for Plus. But personal profiles help the social side for everyone, and a free cosmetic is good for retention. Plus already has nameplates and badges. Decide this with the owner; the server's allowed ids can be per tier either way.

## 7. Moderation

A hue from a fixed list carries no moderation risk: it cannot carry text, images or links. The only abuse is a garish choice, and presets rule that out.

## 8. Effort

| Part | Estimate |
| --- | --- |
| Server: migration, RPC, select change, sql-tests | 0.5 day |
| `UserProfile`, backend mapping, mock data | 0.5 day |
| Drawing the tint on the page and sheet, avatar ring, compact bar, tab strip | 0.5 to 1 day |
| Edit Profile swatches, saving, optimistic update | 0.5 day |
| Contrast tests, plus device checks in both appearances and at partial and full detents | 0.5 day |

## 9. Not determinable from code alone

- How a tinted wash reads on the Liquid Glass sheet at a partial detent with the map behind it. This needs a device.
- Whether people want it, and whether it should be a Plus perk. This is the owner's call.

## 10. Recommendation

Build it as 8 preset tints plus None, free for everyone, picked in Edit Profile and stored as an id in a new `profiles.profile_tint` column set through an RPC. Work out the colour on the device for the current appearance, with the `PillTint` contrast clamp, and draw it behind both profile views and the pieces that are opaque today. Ship the server migration first, then the app.
