-- =============================================================================
-- 004_milestones.sql
--
-- Quieter like and comment notifications. Apply after 001_notifications.sql.
--
-- Until now every like and every comment filed an event, so a seed that did
-- well turned into forty inbox bumps. Now a like or a comment files only when
-- the new count lands on the ladder 1, 2, 3, 5, 10, 20, 50, 100, 250.
--
-- The inbox row is unchanged. It is still one collapsed row per (kind,
-- subject) built by the notifications view, and it still counts the events
-- filed into it; what changes is that between milestones nothing is filed, so
-- the row only resurfaces (and goes unread again) when a milestone is reached.
-- The row's actor list therefore names the people whose reaction crossed a
-- milestone, which is who the headline is about anyway.
--
-- Reposts go through the same trigger function and keep filing every time.
-- Follows and pickups have their own triggers and are not touched here.
--
-- The ladder is mirrored on the client in Models/Milestone.swift
-- (Milestone.thresholds), which drives the mock and the local stand-in.
-- If one moves, move both: Tests/MilestoneChecks.swift reads the line tagged
-- milestone-ladder below and fails if the two differ.
-- =============================================================================

begin;

create or replace function public.meadow_is_milestone(p_count bigint)
returns boolean
language sql
immutable
as $$
  select p_count = any (array[1, 2, 3, 5, 10, 20, 50, 100, 250]::bigint[]); -- milestone-ladder
$$;

comment on function public.meadow_is_milestone(bigint) is
  'The like and comment notification ladder. Mirrors Milestone.thresholds in the app; Tests/MilestoneChecks.swift keeps them equal.';

create or replace function public.meadow_on_activity_reaction()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_author uuid;
  v_count  bigint;
begin
  select a.actor_id into v_author
    from public.activity a
   where a.id = new.activity_id;

  -- Counted from the reaction table itself, after this row's insert, so the
  -- count is the one this reaction produced. Not read from a cached counter
  -- column: a milestone that depends on somebody else's bookkeeping being
  -- current fires twice or never (the same reasoning as meadow_on_collection).
  if TG_ARGV[0] = 'liked' then
    select count(*) into v_count
      from public.activity_likes l
     where l.activity_id = new.activity_id;
  elsif TG_ARGV[0] = 'commented' then
    -- Comments are counted per commenter, not per comment: the dedup index
    -- files one event per actor anyway, and one chatty thread should not
    -- walk a seed up the ladder on its own.
    select count(distinct c.user_id) into v_count
      from public.activity_comments c
     where c.activity_id = new.activity_id;
  end if;

  if TG_ARGV[0] in ('liked', 'commented')
     and not public.meadow_is_milestone(v_count) then
    return new;
  end if;

  perform public.meadow_file_notification(
    v_author, TG_ARGV[0], 'post', new.activity_id, new.user_id);
  return new;
end;
$$;

-- The triggers from 001 already point at this function by name, so replacing
-- the body is the whole migration; nothing is re-created.

commit;

-- Rollback: re-run the meadow_on_activity_reaction definition from
-- 001_notifications.sql, then
--   drop function if exists public.meadow_is_milestone(bigint);
