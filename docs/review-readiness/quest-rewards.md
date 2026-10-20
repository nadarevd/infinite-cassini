# Quest rewards: what the server must change

Status: option A is done. Server: sheepjet migration 049_quest_levels_earned_only.sql (branch review/backend-security, commit a7a230e), not yet applied to any database or tested. App: `QuestLevels.skinSlots` and `skinBySlot` mirror it in this branch. Ship order still applies: apply 049 before the app build goes out.

## The problem
Migration 030's `quest_skin_slots` maps four level rewards to skins that the catalogue (`Meadow/Meadow/Design/Marker/MarkerSkins.json`) lists as Meadow+ skins (`availability: purchasable`, "Part of Meadow+"):

| Slot | Server skin today | Catalogue rarity | Catalogue availability | Server tier label |
|---|---|---|---|---|
| level-3 | brushed-silver | rare | Meadow+ | common |
| level-8 | liquid-glass | rare | Meadow+ | common |
| level-18 | metallic-gold | epic | Meadow+ | rare |
| level-25 | polished-chrome | epic | Meadow+ | epic |
| level-45 | sparkle | epic | earned | legendary |

Two issues follow.
1. A free user reaching level 3, 8, 18 or 25 is told they earned a skin, but the app removes Meadow+ skins from non-members (`MarkerSkinCatalog.owned`), so the reward never appears. The paywall also sells these skins as part of Meadow+. That is a reward that does not arrive (App Review 2.3.1 / 3.1.1 risk).
2. The tier names on levels 3, 8, 18 and 45 do not match the skin's rarity.

## What the app now does
- `QuestLevels.skinSlots` uses the catalogue rarity: 3 rare, 8 rare, 12 rare, 18 epic, 25 epic, 35 epic, 45 epic, 50 legendary. A test checks every level tier against its skin's rarity.
- Debug fixtures no longer show polished chrome as a level reward.
- The weekly Wanderer quest says "Rare skin" only until `quest-walk-2000` is granted; after that it shows XP only.
- The celebration already avoids promising Meadow+ skins to non-members (4ec30c9).
- `QuestLevels.skinBySlot` still mirrors the server's mapping on purpose (comment: "change one, change both"), so it changes with the server.

## Server change (owner picks one)
### Option A (chosen, done): give earned skins at those levels
The earned pool has five skins (frosted-glass, iridescent, eldertree, sparkle, cherry-blossom), so eight distinct earned level skins do not exist yet. Workable mapping without new art:
- level-3, level-8, level-18, level-25: no skin (XP only); delete those rows from `quest_skin_slots`. (eldertree could fill level-18 as a rare, but it is already the plant-25 milestone's reward.)
- keep 12 frosted-glass, 35 iridescent, 45 sparkle, 50 cherry-blossom; set level-45's tier to `epic`

This changes the app's `skinSlots` keys to [12, 35, 45, 50] and the test "each level gives a different skin" count from 8 to 4; update `skinSlots`, `skinBySlot` and that test in the same app build.

### Option B: keep the Meadow+ skins but grant them for real
Make the four skins `earned` for anyone who reaches the level (server writes them to the user's owned skins and the app stops subtracting them for non-members when the slot was earned). Then the paywall must stop listing them as Meadow+ skins. This changes what Meadow+ sells, so it needs a pricing decision.

### In either case
- New migration (do not edit 030): update `quest_skin_slots` rows, fix tier labels (level-3 and level-8 `rare` if they keep a skin, level-18 `epic`, level-45 `epic`).
- Existing users who already hold a `level-3/8/18/25` slot row: leave the rows (history) but make sure `my_progress()` does not report a skin they cannot see, or grant a replacement earned skin.
- Weekly skin quests: `claim_quest` already grants a slot once; confirm it returns no `new_skins` on repeat claims so the celebration does not show one.
- Ship order: server migration first, then the app build whose `skinBySlot` matches it.

## What option A changed (done)
- Server 049: levels 3, 8, 18 and 25 keep their `quest_skin_slots` rows (old rewards reference them) with `skin_id` null; a BEFORE INSERT trigger on `quest_skin_rewards` skips a slot that names no skin, so `claim_quest` answers no `new_skins` for those levels. Level 45 is `epic`. Nobody loses a skin: rewards granted earlier keep their skin and stay in `my_progress()`, and `user_marker_skins` is untouched. Test: `sql-tests/049_quest_levels_earned_only_checks.sql` (not yet run).
- App: `skinSlots` is [12, 35, 45, 50], `skinBySlot` drops the four Meadow+ skins, the tests check every slot gives an earned skin, level 3 gives XP only and level 12 still gives Frosted Glass. The debug fixture no longer shows level 3 or 8 rewards.
