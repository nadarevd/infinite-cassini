-- Meadow — handles are one name whatever the case, and abandoned sign-ups let go
-- =============================================================================
-- A tester could not claim @oliviapebler: the app said "taken", yet nobody by
-- that name could be found. Two server-side causes, both addressed here:
--
--   1. A sign-up that never finished still holds a handle. The auth service's
--      user.create.after hook (auth/src/auth.js) inserts a profile the moment
--      Better Auth creates the user, with a handle made from the email's local
--      part ("oliviapebler@..." becomes @oliviapebler). With email
--      verification on, the account has no session until the link is opened,
--      so the handle chosen in the app is only written after confirmation
--      (PendingProfileDraft). Somebody who never confirms, or starts again
--      with another address or Sign in with Apple, leaves an unverified user
--      whose profile owns the name for good. It has no posts, so the feed's
--      search (which only searched posts) could never show it.
--
--      `meadow_release_abandoned_handles` renames the handle of every profile
--      whose Better Auth user is still unverified after a grace period, and
--      that never planted, posted or signed in, to `unclaimed_<10 hex>`.
--      Nothing is deleted: if the person confirms later they sign in to the
--      same account, and the app's pending draft writes the handle they picked
--      if it is still free. Owner-only and not scheduled; run it by hand.
--
--   2. `profiles.handle` was unique only case-sensitively. Every writer
--      lowercases today (the app's SignupIdentity, the auth hook) and the
--      app's check uses `ilike`, but nothing stopped "Olivia" and "olivia"
--      both existing. A unique index on lower(handle) makes the database the
--      gate. It is created only when no such pair exists yet; otherwise the
--      migration says so in a notice and carries on, so it never fails a
--      deploy.
--
-- People search needs no SQL: `profiles` is readable by anon and
-- authenticated with `using (true)` (001, 009), so the app now searches it
-- directly with `ilike` on handle and display_name.
--
-- Idempotent and transactional.
-- =============================================================================

begin;

-- -----------------------------------------------------------------------------
-- 1. One handle, whatever its case
-- -----------------------------------------------------------------------------
do $$
begin
  if exists (select 1 from public.profiles
              group by lower(handle) having count(*) > 1) then
    raise notice 'profiles_handle_lower_key not created: handles differing only in case exist. '
                 'List them with: select lower(handle), array_agg(handle) from public.profiles '
                 'group by 1 having count(*) > 1;';
  else
    create unique index if not exists profiles_handle_lower_key
      on public.profiles (lower(handle));
  end if;
end;
$$;

-- -----------------------------------------------------------------------------
-- 2. Abandoned sign-ups give their handle back
-- -----------------------------------------------------------------------------
-- Definer rights so it can read Better Auth's tables (016) alongside
-- profiles. Returns what it renamed, so whoever runs it sees which names
-- came free.
create or replace function public.meadow_release_abandoned_handles(
  in_older_than interval default interval '2 days'
)
returns table (profile_id uuid, released_handle text, new_handle text)
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  return query
  with abandoned as (
    select p.id, p.handle as old_handle
      from public.profiles p
      join public."user" u on u.id::text = p.id::text
     where u."emailVerified" is not true
       and u."createdAt" < now() - in_older_than
       and p.handle not like 'unclaimed\_%'
       -- Somebody who has used the app in any way is not abandoned.
       and not exists (select 1 from public.seeds s where s.user_id = p.id)
       and not exists (select 1 from public.activity a where a.actor_id = p.id)
       and not exists (select 1 from public."session" se where se."userId"::text = p.id::text)
  )
  update public.profiles p
     set handle = 'unclaimed_' || substr(replace(p.id::text, '-', ''), 1, 10)
    from abandoned
   where p.id = abandoned.id
  returning p.id, abandoned.old_handle, p.handle;
end;
$$;

revoke execute on function public.meadow_release_abandoned_handles(interval)
  from public, anon, authenticated;

commit;

-- Run by hand as the owner, first as a dry run:
--   begin; select * from public.meadow_release_abandoned_handles(); rollback;
-- then for real:
--   select * from public.meadow_release_abandoned_handles();
--
-- Rollback:
-- begin;
--   drop function if exists public.meadow_release_abandoned_handles(interval);
--   drop index if exists public.profiles_handle_lower_key;
-- commit;
