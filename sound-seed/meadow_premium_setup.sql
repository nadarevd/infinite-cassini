-- ============================================
-- meadow_premium_setup.sql
-- ============================================
-- Run this in the Supabase SQL Editor to add
-- premium subscription support.
--
-- Prerequisites: supabase_onboarding_setup.sql must be run first.

begin;

-- 1. Add is_premium flag to user profiles
alter table public.user_profiles
  add column if not exists is_premium boolean not null default false;

-- 2. Subscriptions table — written by the Stripe webhook edge function
create table if not exists public.subscriptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  stripe_customer_id text not null,
  stripe_subscription_id text not null unique,
  stripe_price_id text not null,
  status text not null,           -- 'active' | 'past_due' | 'canceled' | 'trialing'
  current_period_end timestamptz,
  cancel_at_period_end boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists subscriptions_user_id_idx on public.subscriptions(user_id);
create index if not exists subscriptions_stripe_sub_idx on public.subscriptions(stripe_subscription_id);

-- 3. Keep updated_at fresh
create or replace function public.set_current_timestamp_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists set_subscriptions_updated_at on public.subscriptions;
create trigger set_subscriptions_updated_at
  before update on public.subscriptions
  for each row execute function public.set_current_timestamp_updated_at();

-- 4. RLS: users can only read their own subscription row
alter table public.subscriptions enable row level security;

drop policy if exists "Users can read own subscription" on public.subscriptions;
create policy "Users can read own subscription"
  on public.subscriptions for select
  using (auth.uid() = user_id);

-- Service role (webhook) can do anything — handled via the edge function using
-- the service role key, which bypasses RLS automatically.

-- 5. Helper function called by the webhook to sync premium status
create or replace function public.sync_premium_status(
  p_user_id uuid,
  p_status text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.user_profiles
  set is_premium = (p_status in ('active', 'trialing'))
  where user_id = p_user_id;
end;
$$;

commit;
