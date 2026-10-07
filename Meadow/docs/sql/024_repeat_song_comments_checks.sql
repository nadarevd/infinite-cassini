-- Checks for 024_repeat_song_comments.sql. THROWAWAY database only, with
-- sql/001..024 applied, run as the owner. Self-contained: its own three people.
-- Ends with "ALL REPEAT SONG COMMENT CHECKS PASSED".
--
-- Destination: sheepjet services/meadow/sql-tests/024_repeat_song_comments_checks.sql
--
-- O owns the profile and its song, M comments, B is blocked by O.

\set ON_ERROR_STOP on

create or replace function pg_temp.expect(ok boolean, label text) returns void language plpgsql as $$
begin
  if ok is distinct from true then raise exception 'FAIL: %', label; end if;
  raise notice 'pass: %', label;
end $$;

create or replace function pg_temp.as_user(uid text) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

-- A write that must be refused; true if it was.
create or replace function pg_temp.refused(sql text) returns boolean language plpgsql as $$
begin
  execute sql;
  return false;
exception when others then
  return true;
end $$;

select set_config('request.jwt.claims', '{}', false);

insert into public.profiles (id, handle, display_name) values
  ('24000000-0000-0000-0000-00000000000a', 'repeat_o', 'O'),
  ('24000000-0000-0000-0000-00000000000b', 'repeat_m', 'M'),
  ('24000000-0000-0000-0000-00000000000c', 'repeat_b', 'B')
on conflict do nothing;
update public.profiles
   set favorite_track = '{"provider":"previewCatalog","providerTrackID":"111","title":"Song","artistName":"Artist"}'
 where id = '24000000-0000-0000-0000-00000000000a';
delete from public.repeat_song_comments where owner_id::text like '24000000-%';
delete from public.user_blocks where blocker_id::text like '24000000-%';
insert into public.user_blocks (blocker_id, blocked_id)
values ('24000000-0000-0000-0000-00000000000a', '24000000-0000-0000-0000-00000000000c');

-- ---------------------------------------------------------------- writing
begin;
set local role authenticated;
select pg_temp.as_user('24000000-0000-0000-0000-00000000000b');
insert into public.repeat_song_comments (owner_id, track_id, user_id, text)
values ('24000000-0000-0000-0000-00000000000a', 'previewCatalog:111',
        '24000000-0000-0000-0000-00000000000b', 'great pick');
select pg_temp.expect((select count(*) = 1 from public.repeat_song_comments_with_authors
                        where owner_id = '24000000-0000-0000-0000-00000000000a'
                          and track_id = 'previewCatalog:111' and author_handle = 'repeat_m'),
                      'M comments on the current song and reads it back with an author');
select pg_temp.expect(pg_temp.refused($$insert into public.repeat_song_comments (owner_id, track_id, user_id, text)
  values ('24000000-0000-0000-0000-00000000000a', 'previewCatalog:999', '24000000-0000-0000-0000-00000000000b', 'old')$$),
                      'a song that is not on repeat now is refused');
select pg_temp.expect(pg_temp.refused($$insert into public.repeat_song_comments (owner_id, track_id, user_id, text)
  values ('24000000-0000-0000-0000-00000000000a', 'previewCatalog:111', '24000000-0000-0000-0000-00000000000a', 'forged')$$),
                      'writing as somebody else is refused');
select pg_temp.expect(pg_temp.refused($$insert into public.repeat_song_comments (owner_id, track_id, user_id, text, created_at)
  values ('24000000-0000-0000-0000-00000000000a', 'previewCatalog:111', '24000000-0000-0000-0000-00000000000b', 'x', now() - interval '1 year')$$),
                      'created_at is not in the insert grant');
select pg_temp.expect(pg_temp.refused($$select text from public.repeat_song_comments$$),
                      'the base table is not readable beyond its id');
commit;

begin;
set local role authenticated;
select pg_temp.as_user('24000000-0000-0000-0000-00000000000c');
select pg_temp.expect(pg_temp.refused($$insert into public.repeat_song_comments (owner_id, track_id, user_id, text)
  values ('24000000-0000-0000-0000-00000000000a', 'previewCatalog:111', '24000000-0000-0000-0000-00000000000c', 'hi')$$),
                      'somebody O blocked cannot comment on O''s song');
rollback;

-- ---------------------------------------------------------------- reading and deleting
begin;
set local role anon;
select pg_temp.expect(pg_temp.refused($$select * from public.repeat_song_comments_with_authors$$),
                      'signed out cannot read threads');
rollback;

begin;
set local role authenticated;
select pg_temp.as_user('24000000-0000-0000-0000-00000000000a');
delete from public.repeat_song_comments where owner_id = '24000000-0000-0000-0000-00000000000a';
select pg_temp.expect((select count(*) = 0 from public.repeat_song_comments_with_authors
                        where owner_id = '24000000-0000-0000-0000-00000000000a'),
                      'the owner can clear comments on their own profile');
rollback;

select set_config('request.jwt.claims', '{}', false);
delete from public.profiles where id = '24000000-0000-0000-0000-00000000000b';
select pg_temp.expect((select count(*) = 0 from public.repeat_song_comments
                        where user_id = '24000000-0000-0000-0000-00000000000b'),
                      'deleting the author removes their comments');
delete from public.profiles where id::text like '24000000-%';

\echo ALL REPEAT SONG COMMENT CHECKS PASSED
