# Demo account and review seeds

Plan for the account App Review signs into, and the seeds that make sure the
reviewer sees Meadow working. Written 19 October 2026 from a read-only look at
sheepjet `services/meadow` (migrations up to 044, `scripts/review-seeds.sql`,
`scripts/review-seeds-remove.sql`, `auth/src/app-store.js`).

**Nothing in this file has been run.** Every command is for the owner, on the
Mac mini, after a backup. Claude does not run anything against production.

---

## 1. How accounts and seeds are stored (for orientation)

| Thing | Where | Notes |
|---|---|---|
| Sign-in identity | `public."user"` (Better Auth, in the auth service) | `email`, `"emailVerified"` |
| Profile | `public.profiles` | `handle`, `is_premium` (derived) |
| Meadow+ state | `public.meadow_plus_members` (042) | `plus_status` is `free`, `plus` or `founding`; `founding_number` set only for Founding |
| Founding rule | `meadow_private.plus_on_signup()` trigger (042, UTC fix in 043) | Every account created before `meadow_paid_launch_date()` becomes Founding. That date is now 2026-11-04 (sql/050), so accounts created on or after 4 November 2026 are free |
| Sandbox purchases | `auth/src/app-store.js` `sandboxPolicy()` | Refused unless `MEADOW_APPSTORE_ALLOW_SANDBOX=true` or the Meadow user id is in `MEADOW_APPSTORE_SANDBOX_ACCOUNTS` |
| Seeds | `public.seeds` | `location` is a geography point; `expires_at` decides lifetime |

---

## 2. Create the demo account (owner, on a phone)

Create it in the app like a real person. Use the **App Store build in review's
nearest equivalent**, the latest TestFlight build, so sign-up runs the same code.

1. Sign up with email and password. Use an address you can read, for example
   `you+meadowreview@gmail.com`. Use a password that is not used anywhere else;
   it will be pasted into App Store Connect.
2. Verify the email from the inbox. The reviewer cannot do this step.
3. Name `Meadow Review`, handle `meadowreview`. Skip the "How did you hear"
   question. Skip any invite code.
4. Allow location (While Using). Plant nothing from this account. Its own
   seeds go into its own garden and would not show up as something to find.
5. Sign out, sign back in, to prove the password.
6. Record the email and password in your password manager, then in App Store
   Connect → App Review Information → Sign-in required. Never commit them.

If the verification mail does not arrive (single mail provider, see
SHIPPING.md), the owner can mark the address verified directly:

```sql
-- Run in a transaction; check it says UPDATE 1 before COMMIT.
begin;
update public."user" set "emailVerified" = true
 where email = 'you+meadowreview@gmail.com';
-- expect: UPDATE 1
commit;
```

---

## 3. Find the demo account's id (needed for section 4 and 5)

```sql
select p.id, p.handle, m.plus_status, m.founding_number
  from public.profiles p
  left join public.meadow_plus_members m on m.user_id = p.id
 where p.handle = 'meadowreview';
```

For an account created before 2026-11-04 this shows `plus_status = founding`
and a member number: `meadow_paid_launch_date()` is 2026-11-04 (sql/050), and
every account created before that day is Founding.

---

## 4. Only if the submitted build sells Meadow+ (`BetaMode.paidLaunch = true`)

A Founding account already has Meadow+, so the reviewer would never see the
paywall and could not test the purchase (Guideline 2.1 and 3.1.2 need the IAP
to be testable). Two changes, both reversible.

### 4a. Make the demo account free

```sql
\set ON_ERROR_STOP on
begin;
update public.meadow_plus_members
   set plus_status = 'free', founding_number = null, founding_since = null,
       plus_expires_at = null, updated_at = now()
 where user_id = (select id from public.profiles where handle = 'meadowreview');
-- expect: UPDATE 1
delete from public.meadow_tester_grants
 where user_id = (select id from public.profiles where handle = 'meadowreview');
select meadow_private.plus_refresh((select id from public.profiles where handle = 'meadowreview'));
select handle, is_premium from public.profiles where handle = 'meadowreview';
-- expect: is_premium = f
commit;
```

Its Founding number becomes a gap; numbers are never reused (facts F28), so
that is expected. Do not give this number to anyone else.

### 4b. Let the demo account's sandbox purchases grant Meadow+

In the auth service's `.env` on the Mac mini, add the demo account's id from
section 3:

```
MEADOW_APPSTORE_SANDBOX_ACCOUNTS=<demo account uuid>
```

As of 24 October 2026 the allowlist already holds three accounts: appreview,
plustest1 and plustest2. Add to the list (comma separated) rather than
replacing it.

then restart only the auth container (`docker compose up -d meadow-auth`, or
however `deploy.sh` restarts it). Do **not** set
`MEADOW_APPSTORE_ALLOW_SANDBOX=true`: that would let every TestFlight tester
grant themselves Meadow+ for free.

After approval: remove the review account's id from the variable (keep any
test accounts still in use) and restart again.

---

## 5. Review seeds near Apple Park and around Cupertino

### 5a. The existing script

`sheepjet/services/meadow/scripts/review-seeds.sql` plants 20 real songs at
four spots (Apple Park Visitor Center, Infinite Loop, Main Street Cupertino,
Memorial Park), 5 per spot, from two planter accounts, lasting 45 days.

Two notes from reading it on 19 Oct:
- Its header comments still say "visible within 200 m" and "the free tier's 7
  days". The app now uses 500 m and 50 m, and free seeds after paid launch last
  5 days. The SQL itself is fine; only the comments are stale.
- It was tested in September against migrations up to 034. It inserts into
  `public.seeds` directly. 042 added `is_auto` with a default, so the insert
  still fits, but run it with the dry-run pattern below first.

Neither planter may be `meadowreview`.

```sh
# On the Mac mini, from the sheepjet checkout, after a backup.
docker exec -i meadow-db psql -U meadow -d meadow \
  -v planter_a=YOURHANDLE -v planter_b=SECONDHANDLE \
  < services/meadow/scripts/review-seeds.sql
# prints: planted: 20
```

### 5b. Extra cluster inside the Apple Park ring (37.3349, -122.0090)

The Visitor Center spot is about 400 m from the ring's centre, so a reviewer
inside Apple Park sees those seeds only as mysteries. This adds 6 seeds around
the ring, close enough that someone anywhere on the campus walks within 50 m of
one. It copies songs from the seeds 5a just planted, so run 5a first.

Save as `review-seeds-apple-park.sql` on the Mac mini (not committed to
sheepjet by this lane):

```sql
-- Dry run: -v action=rollback. Real run: -v action=commit.
\set ON_ERROR_STOP on
begin;

create temp table review_planters on commit drop as
  select 0 as slot, id from public.profiles where handle = :'planter_a'
  union all
  select 1, id from public.profiles where handle = :'planter_b';

do $$
begin
  if (select count(*) from review_planters) <> 2 then
    raise exception 'planter_a and planter_b must be two existing, different handles';
  end if;
end $$;

-- Six spots: ring centre, and N/E/S/W/NE of it at about 200 m.
with spots(n, lat, lng) as (values
  (0, 37.33490, -122.00900),
  (1, 37.33670, -122.00900),
  (2, 37.33490, -122.00675),
  (3, 37.33310, -122.00900),
  (4, 37.33490, -122.01125),
  (5, 37.33620, -122.00740)
), songs as (
  select s.*, row_number() over (order by s.created_at) - 1 as n
    from public.seeds s
   where s.user_id in (select id from review_planters)
     and s.place_name = 'Cupertino'
     and s.expires_at > now()
   limit 6
)
insert into public.seeds (user_id, provider, provider_track_id, track_name, artist_name,
                          album_name, album_art_url, preview_url, genre, message,
                          location, place_ids, place_name, created_at, expires_at)
select songs.user_id, songs.provider, songs.provider_track_id, songs.track_name,
       songs.artist_name, songs.album_name, songs.album_art_url, songs.preview_url,
       songs.genre, songs.message,
       st_setsrid(st_makepoint(spots.lng, spots.lat), 4326)::geography,
       array['city:cupertino'], 'Cupertino',
       now() - interval '3 hours', now() + interval '45 days'
  from spots join songs using (n);

select count(*) as apple_park_seeds from public.seeds
 where user_id in (select id from review_planters)
   and st_dwithin(location, st_setsrid(st_makepoint(-122.0090, 37.3349), 4326)::geography, 260);
-- expect 6 (plus any Visitor Center seeds that fall inside 260 m, usually none)

:action;
```

```sh
docker exec -i meadow-db psql -U meadow -d meadow \
  -v planter_a=YOURHANDLE -v planter_b=SECONDHANDLE -v action=rollback \
  < review-seeds-apple-park.sql
# looks right? run again with -v action=commit
```

`review-seeds-remove.sql` already removes these: it deletes every seed by the
two planters within 5 km of (37.3280, -122.0200), and the ring is about 1.2 km
from that point.

### 5c. A reviewer who is not in Cupertino

There is no honest way to put seeds next to every reviewer. Meadow does not
fake location in Release builds, and should not. So the notes give three
routes that work anywhere:

1. **The tour.** Profile → gear icon → Help → "How Meadow works". Plays the
   whole loop with sample content and no location.
2. **The compass.** It points to the nearest seed at any distance (sheepjet
   035), so the reviewer sees the map is alive even if the nearest seed is in
   Cupertino or Toronto.
3. **The video.** Section 6.

Optional, if the owner wants more cover: run 5a/5b again with a second centre
near Apple's other large review offices. Only do this with real songs from
real accounts, and remove them afterwards; never place content the owner
cannot stand behind.

### 5d. Checks before submitting

From the Simulator, signed in as `meadowreview`, Release build, real server:

```sh
xcrun simctl location booted set 37.3349,-122.0090   # Apple Park ring
xcrun simctl location booted set 37.3325,-122.0054   # Visitor Center
xcrun simctl location booted set 37.3318,-122.0304   # Infinite Loop
```

At each: question marks appear, the nearest seed reveals, Collect works,
the preview plays, "Open in Apple Music" opens the song.

### 5e. After approval

```sh
docker exec -i meadow-db psql -U meadow -d meadow \
  -v planter_a=YOURHANDLE -v planter_b=SECONDHANDLE \
  < services/meadow/scripts/review-seeds-remove.sql
```

Keep the demo account (later versions are reviewed too), but undo 4b.

---

## 6. The screen recording

Several developers report App Review asking for a video for location-based
apps. Record it before submitting and put the link in the notes.

- On a real iPhone, Control Centre → Screen Recording, microphone off.
- One take, 2 to 3 minutes, on a real walk in Toronto where seeds exist:
  open Meadow → Explore map with question marks → walk toward one, distance
  counting down → it reveals at 50 m → play the preview → Collect → Garden
  shows it → plant a song with the + button → open the feed → Settings → Help
  → "How Meadow works".
- Show only the owner's own account and public content. No other person's
  email or exact home location.
- Upload unlisted (YouTube unlisted, or a private link that needs no sign-in).
  Paste the link into the notes and the App Review Information "Attachment"
  if preferred.
