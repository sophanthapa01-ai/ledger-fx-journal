-- Ledger FX: tables for the forex trading journal.
-- Every row belongs to one signed-in user (user_id) and Row Level Security
-- lets each user read and write only their own rows.
-- Tables are prefixed fxj_ so they can live beside other apps in one project.

create table if not exists public.fxj_journals (
  id            text primary key,
  user_id       uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name          text not null,
  type          text not null default 'Live',
  currency      text not null default 'USD',
  start_balance double precision not null default 0,
  demo          boolean not null default false,
  sort_order    integer not null default 0,
  updated_at    timestamptz not null default now()
);

create table if not exists public.fxj_strategies (
  id          text primary key,
  user_id     uuid not null default auth.uid() references auth.users(id) on delete cascade,
  journal_id  text not null references public.fxj_journals(id) on delete cascade,
  name        text not null,
  timeframe   text,
  description text,
  rules       text[] not null default '{}',
  img_ids     text[] not null default '{}',
  color       text,
  sort_order  integer not null default 0,
  updated_at  timestamptz not null default now()
);

create table if not exists public.fxj_trades (
  id            text primary key,
  user_id       uuid not null default auth.uid() references auth.users(id) on delete cascade,
  journal_id    text not null references public.fxj_journals(id) on delete cascade,
  trade_date    date,
  trade_time    text,
  pair          text not null,
  dir           text not null default 'long' check (dir in ('long','short')),
  strategy_id   text,
  session       text,
  grade         text,
  entry         double precision,
  sl            double precision,
  tp            double precision,
  exit_price    double precision,
  lots          double precision,
  pnl           double precision not null default 0,
  pips          double precision,
  risk_amt      double precision,
  emotion       text,
  mistake       text,
  followed_plan text,
  notes         text,
  link          text,
  img_ids       text[] not null default '{}',
  extra         jsonb not null default '{}'::jsonb,
  created_ms    bigint,
  updated_at    timestamptz not null default now()
);

create table if not exists public.fxj_review_notes (
  id          text primary key,
  user_id     uuid not null default auth.uid() references auth.users(id) on delete cascade,
  journal_id  text not null references public.fxj_journals(id) on delete cascade,
  note_date   date,
  title       text,
  body        text not null default '',
  created_ms  bigint,
  updated_at  timestamptz not null default now()
);

-- One row per screenshot file kept in the private fxj-screenshots bucket.
create table if not exists public.fxj_screenshots (
  id          text primary key,
  user_id     uuid not null default auth.uid() references auth.users(id) on delete cascade,
  path        text not null,
  created_at  timestamptz not null default now()
);

create index if not exists fxj_journals_user_idx      on public.fxj_journals(user_id);
create index if not exists fxj_strategies_user_idx    on public.fxj_strategies(user_id);
create index if not exists fxj_strategies_journal_idx on public.fxj_strategies(journal_id);
create index if not exists fxj_trades_user_idx        on public.fxj_trades(user_id);
create index if not exists fxj_trades_journal_idx     on public.fxj_trades(journal_id, trade_date);
create index if not exists fxj_notes_user_idx         on public.fxj_review_notes(user_id);
create index if not exists fxj_notes_journal_idx      on public.fxj_review_notes(journal_id);
create index if not exists fxj_screenshots_user_idx   on public.fxj_screenshots(user_id);

-- Row Level Security: owner-only access, signed-in users only.
do $$
declare t text;
begin
  foreach t in array array['fxj_journals','fxj_strategies','fxj_trades','fxj_review_notes','fxj_screenshots'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists "%s owner select" on public.%I', t, t);
    execute format('drop policy if exists "%s owner insert" on public.%I', t, t);
    execute format('drop policy if exists "%s owner update" on public.%I', t, t);
    execute format('drop policy if exists "%s owner delete" on public.%I', t, t);
    execute format('create policy "%s owner select" on public.%I for select to authenticated using ((select auth.uid()) = user_id)', t, t);
    execute format('create policy "%s owner insert" on public.%I for insert to authenticated with check ((select auth.uid()) = user_id)', t, t);
    execute format('create policy "%s owner update" on public.%I for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id)', t, t);
    execute format('create policy "%s owner delete" on public.%I for delete to authenticated using ((select auth.uid()) = user_id)', t, t);
    execute format('revoke all on public.%I from anon', t);
    execute format('grant select, insert, update, delete on public.%I to authenticated', t);
  end loop;
end $$;

-- Keep updated_at current on every change.
create or replace function public.fxj_touch_updated_at()
returns trigger language plpgsql set search_path = '' as $$
begin new.updated_at := now(); return new; end $$;

do $$
declare t text;
begin
  foreach t in array array['fxj_journals','fxj_strategies','fxj_trades','fxj_review_notes'] loop
    execute format('drop trigger if exists %I on public.%I', t || '_touch', t);
    execute format('create trigger %I before update on public.%I for each row execute function public.fxj_touch_updated_at()', t || '_touch', t);
  end loop;
end $$;

-- Private bucket for screenshots. Files live at <user_id>/<image_id>.jpg.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('fxj-screenshots', 'fxj-screenshots', false, 5242880, array['image/jpeg','image/png','image/webp'])
on conflict (id) do nothing;

drop policy if exists "fxj screenshots owner select" on storage.objects;
drop policy if exists "fxj screenshots owner insert" on storage.objects;
drop policy if exists "fxj screenshots owner update" on storage.objects;
drop policy if exists "fxj screenshots owner delete" on storage.objects;
create policy "fxj screenshots owner select" on storage.objects for select to authenticated
  using (bucket_id = 'fxj-screenshots' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "fxj screenshots owner insert" on storage.objects for insert to authenticated
  with check (bucket_id = 'fxj-screenshots' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "fxj screenshots owner update" on storage.objects for update to authenticated
  using (bucket_id = 'fxj-screenshots' and (storage.foldername(name))[1] = (select auth.uid())::text)
  with check (bucket_id = 'fxj-screenshots' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "fxj screenshots owner delete" on storage.objects for delete to authenticated
  using (bucket_id = 'fxj-screenshots' and (storage.foldername(name))[1] = (select auth.uid())::text);
