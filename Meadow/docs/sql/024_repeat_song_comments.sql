-- Meadow — comments on the song a profile has on repeat
-- =============================================================================
-- Destination: sheepjet services/meadow/sql/024_repeat_song_comments.sql
-- (kept here until it is copied across; the app degrades without it).
--
-- A profile's "On repeat" song (`profiles.favorite_track`, 002) now opens in
-- the same player as a seed, conversation included. It is not a seed: it has
-- no place and no expiry, so it has no row in `seeds` or `activity` for
-- `activity_comments` to hang off. It gets its own thread here.
--
-- 1. `repeat_song_comments` is keyed on the profile *and* the song
--    (`track_id`, the app's `MusicTrack.id`, "provider:providerTrackID"). A
--    thread is about one song: changing your song starts a fresh one rather
--    than leaving last month's comments under this month's music. Old threads
--    are kept, not deleted, so putting a song back brings its thread back.
--
-- 2. You can only comment on the song somebody has on repeat *now*. The
--    insert policy reads the owner's current `favorite_track`, so a stale
--    screen cannot write into a thread nobody can reach, and nobody can
--    comment on a profile that has blocked or muted them, or that they hide.
--
-- 3. Read through `repeat_song_comments_with_authors`, filtered like 023's
--    `activity_comments_with_authors`: a blocked or muted author's comments,
--    and anything the viewer reported (subject_kind 'comment'), are not
--    returned. Threads on a profile the viewer hides are not returned at all.
--
-- 4. Deleting: your own comment, or any comment in a thread on your profile.
--    Account deletion cascades both ways (owner and author).
--
-- 5. Rate limited with the same ceiling as replies (010).
--
-- Idempotent and transactional.
-- =============================================================================

begin;

do $$
begin
  if not exists (select 1 from information_schema.columns
                  where table_schema = 'public' and table_name = 'profiles' and column_name = 'is_official') then
    raise exception 'Apply 023_pins_official_and_deletes.sql first.';
  end if;
end $$;

-- -----------------------------------------------------------------------------
-- 1. The table
-- -----------------------------------------------------------------------------
create table if not exists public.repeat_song_comments (
  id          uuid primary key default gen_random_uuid(),
  owner_id    uuid not null references public.profiles(id) on delete cascade,
  track_id    text not null check (char_length(track_id) between 1 and 200),
  user_id     uuid not null references public.profiles(id) on delete cascade,
  text        text not null check (char_length(text) between 1 and 500),
  created_at  timestamptz not null default now()
);

comment on table public.repeat_song_comments is
  'The conversation under a profile''s On repeat song. One thread per (owner, track_id); track_id is the app''s MusicTrack.id.';

create index if not exists idx_repeat_song_comments_thread
  on public.repeat_song_comments (owner_id, track_id, created_at);
-- 010's rate limit counts by author and time.
create index if not exists idx_repeat_song_comments_user_time
  on public.repeat_song_comments (user_id, created_at);

-- -----------------------------------------------------------------------------
-- 2. Row-level security
-- -----------------------------------------------------------------------------
alter table public.repeat_song_comments enable row level security;

drop policy if exists repeat_song_comments_read   on public.repeat_song_comments;
drop policy if exists repeat_song_comments_insert on public.repeat_song_comments;
drop policy if exists repeat_song_comments_delete on public.repeat_song_comments;

-- As 002's activity_comments_read: the view does the filtering.
create policy repeat_song_comments_read on public.repeat_song_comments for select
  using (true);

-- Yours, and only on the song the owner has on repeat right now.
create policy repeat_song_comments_insert on public.repeat_song_comments for insert
  with check (
    user_id = public.current_user_id()
    and not meadow_private.hides_actor(owner_id)
    and exists (
      select 1 from public.profiles p
       where p.id = owner_id
         and p.favorite_track is not null
         and (p.favorite_track->>'provider') || ':' || (p.favorite_track->>'providerTrackID') = track_id));

-- Yours, or anything said on your own profile.
create policy repeat_song_comments_delete on public.repeat_song_comments for delete
  using (user_id = public.current_user_id() or owner_id = public.current_user_id());

-- -----------------------------------------------------------------------------
-- 3. The thread view (023's comment columns, plus the thread key)
-- -----------------------------------------------------------------------------
create or replace view public.repeat_song_comments_with_authors as
select
  c.id, c.owner_id, c.track_id, c.user_id, c.text, c.created_at,
  p.handle       as author_handle,
  p.display_name as author_display_name,
  p.avatar_url   as author_avatar_url,
  coalesce(p.is_curator, false)  as author_is_curator,
  coalesce(p.is_official, false) as author_is_official
from public.repeat_song_comments c
-- left join, as in 002: a comment whose author row is gone must still render.
left join public.profiles p on p.id = c.user_id
where c.user_id = public.current_user_id()
   or (not meadow_private.hides_actor(c.user_id)
       and not meadow_private.hides_actor(c.owner_id)
       and not meadow_private.reported_by_viewer('comment', c.id));

-- -----------------------------------------------------------------------------
-- 4. Rate limit: 010's trigger, the replies ceiling
-- -----------------------------------------------------------------------------
drop trigger if exists trg_rate_limit on public.repeat_song_comments;
create trigger trg_rate_limit before insert on public.repeat_song_comments
  for each row execute function public.meadow_rate_limit('user_id', '60', '3600');

-- -----------------------------------------------------------------------------
-- 5. Grants, in 009's shape: only the id back from an insert, reads through
--    the view, signed-in people only.
-- -----------------------------------------------------------------------------
revoke all on public.repeat_song_comments, public.repeat_song_comments_with_authors
  from anon, authenticated;

grant select (id) on public.repeat_song_comments to authenticated;
grant insert (owner_id, track_id, user_id, text) on public.repeat_song_comments to authenticated;
grant delete on public.repeat_song_comments to authenticated;
grant select on public.repeat_song_comments_with_authors to authenticated;

commit;

-- =============================================================================
-- Rollback:
-- =============================================================================
-- begin;
--   drop view if exists public.repeat_song_comments_with_authors;
--   drop table if exists public.repeat_song_comments;
-- commit;
