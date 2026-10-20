# User-generated content (Guidelines 1.1, 1.2, 5.1.1)

Meadow lets people plant songs (seeds) at places, write posts and replies,
comment on seeds and songs, and keep a public profile. This page lists every
place a person can put something other people see, and the controls on each.

## Controls that apply everywhere

- **Terms with no tolerance for objectionable content.** Every new account
  ticks "I agree to the Terms and Privacy Policy, including Meadow's rules on
  abuse and objectionable content" before the account exists (email sign up).
  The welcome screen, where Sign in with Apple starts, says "By continuing,
  you agree to the Terms of Use and Privacy Policy. Meadow has no tolerance
  for abusive people or objectionable content." The Terms (plantasong.com/terms,
  "Acceptable use" and "Reports and enforcement") forbid harassment, hate
  speech, sexual content, content involving minors, violence, self-harm,
  impersonation and spam. Terms are also in Settings.
- **Filter before posting.** Text is checked on the phone before it is sent
  (`ObjectionableText`), for seed notes, posts, replies, comments, and the
  display name, handle, bio, website and location on a profile. A refused
  write says "That includes words Meadow doesn't allow. Change it and try
  again." and is never shown. The server applies the same filter to every
  write, so text cannot get past it by skipping the app. The list holds
  slurs only; everything else goes through reports.
- **Report.** The "..." menu on every seed, post, reply, comment and profile
  opens Report with nine reasons (spam, harassment, hate, sexual, violence,
  self-harm, illegal, impersonation, other) and an optional note. The item
  disappears for the reporter at once. Self-harm reports show a helpline
  link before sending.
- **Timely response.** Reports reach the Meadow team by email every 15
  minutes. Each is resolved within 24 hours: the content is removed, the
  report dismissed, or the account banned (banned emails and Apple ids
  cannot sign up again).
- **Block.** The same menu blocks the author. A block is mutual: neither
  person sees the other's seeds, posts, replies or comments, and any follow
  between them is removed. Blocking also clears the person's seeds from the
  map at once. Their profile then shows "You blocked @handle" with Unblock,
  and they no longer appear in people search or follow lists. Mute is a
  quieter, one-way option. Blocked and muted accounts are listed in
  Settings > Blocked accounts / Muted accounts.
- **Contact.** Settings > "Contact us about safety" (support@plantasong.com),
  also on plantasong.com/terms#contact and the App Store support URL.

## Surfaces

| Surface | Who sees it | Filter on create | Report | Block hides it |
|---|---|---|---|---|
| Seed note ("Why this song, why here?") | People nearby, the feed | Yes | Seed menu (map sheet, player) | Yes (server: nearby, nearest, seed cards) |
| Song choice | Same | Apple Music catalogue only, no free text | Seed menu | Yes |
| Posts (text, photos, video) | Feed, profile, search | Text yes; media by report | Post menu (feed row, post detail) | Yes (server: activity feed) |
| Replies to posts | Post detail, profile Replies | Yes | Reply menu | Yes (server: comments view) |
| Comments on seeds and songs | Seed sheet, player | Yes | Comment menu (seed sheet, player) | Yes (server) |
| Display name, handle | Everywhere | Yes (handle matched inside the word too) | Profile menu | Yes |
| Bio, website, location | Profile | Yes (website and location also checked by the server) | Profile menu | Profile shows "You blocked" |
| Avatar, banner | Profile, rows | By report; removal clears them | Profile menu | Same |
| Notifications | Recipient | Built from the above | Via the item | Yes (server) |

Private only, not shared: Apple Music playlist names (written to the
person's own library), search text, report notes.

## Testing in review

Use the demo account in the review notes. On any seed, post or comment,
tap "..." to see Report, Mute and Block. Settings has Blocked accounts,
Muted accounts and Contact us about safety.
