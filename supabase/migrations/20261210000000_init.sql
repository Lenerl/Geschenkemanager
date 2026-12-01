-- Erweiterung für sichere Zufalls-Tokens (z. B. für Freigabelinks)
create extension if not exists "pgcrypto";

-- 1. Personen (z. B. Jonas, Mama) mit Geburtstag
create table if not exists public.persons (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null check (char_length(trim(name)) > 0),
  birthday date not null,
  notes text default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 2. Geschenkideen, offene Aufgaben & Historie (verschenkte Geschenke)
create table if not exists public.gift_items (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  person_id uuid not null references public.persons(id) on delete cascade,
  title text not null check (char_length(trim(title)) > 0),
  occasion text not null default 'Geburtstag'
    check (occasion in ('Geburtstag', 'Weihnachten', 'Sonstiges')),
  link text default ''
    check (link = '' or link ~* '^https?://'),
  tasks text default '',
  status text not null default 'idea'
    check (status in ('idea', 'gifted')),
  gifted_date date,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint gifted_date_consistency check (
    (status = 'gifted' and gifted_date is not null) or
    (status = 'idea' and gifted_date is null)
  )
);

-- 3. Protokoll für versendete Erinnerungen (verhindert doppelten Versand)
create table if not exists public.reminder_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  person_id uuid not null references public.persons(id) on delete cascade,
  reminder_type text not null check (reminder_type in ('birthday', 'christmas')),
  due_date date not null,
  sent_at timestamptz not null default now(),
  constraint unique_reminder_per_day unique (user_id, person_id, reminder_type, due_date)
);

-- 4. Freigabelinks für ausgewählte Ideen (mit Ablaufdatum & Widerruf)
create table if not exists public.share_links (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  token text not null unique default encode(gen_random_bytes(24), 'hex'),
  expires_at timestamptz not null,
  revoked boolean not null default false,
  created_at timestamptz not null default now()
);

create table if not exists public.share_link_items (
  share_link_id uuid not null references public.share_links(id) on delete cascade,
  gift_item_id uuid not null references public.gift_items(id) on delete cascade,
  primary key (share_link_id, gift_item_id)
);

-- Indizes für schnellere Abfragen
create index if not exists idx_persons_user_id on public.persons(user_id);
create index if not exists idx_gift_items_user_person on public.gift_items(user_id, person_id);
create index if not exists idx_reminder_logs_user_date on public.reminder_logs(user_id, due_date);

-- updated_at automatisch aktualisieren
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists trg_persons_updated_at on public.persons;
create trigger trg_persons_updated_at
before update on public.persons
for each row execute function public.set_updated_at();

drop trigger if exists trg_gift_items_updated_at on public.gift_items;
create trigger trg_gift_items_updated_at
before update on public.gift_items
for each row execute function public.set_updated_at();

-- ==========================================
-- Row Level Security (RLS) aktivieren
-- ==========================================
alter table public.persons enable row level security;
alter table public.gift_items enable row level security;
alter table public.reminder_logs enable row level security;
alter table public.share_links enable row level security;
alter table public.share_link_items enable row level security;

-- Policies für persons: nur eigener Zugriff
create policy "persons_select_own" on public.persons
  for select using (auth.uid() = user_id);
create policy "persons_insert_own" on public.persons
  for insert with check (auth.uid() = user_id);
create policy "persons_update_own" on public.persons
  for update using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "persons_delete_own" on public.persons
  for delete using (auth.uid() = user_id);

-- Policies für gift_items: nur eigener Zugriff
create policy "gift_items_select_own" on public.gift_items
  for select using (auth.uid() = user_id);
create policy "gift_items_insert_own" on public.gift_items
  for insert with check (auth.uid() = user_id);
create policy "gift_items_update_own" on public.gift_items
  for update using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "gift_items_delete_own" on public.gift_items
  for delete using (auth.uid() = user_id);

-- Policies für reminder_logs: nur eigener Lesezugriff (Versand läuft serverseitig per Edge Function / Service Role)
create policy "reminder_logs_select_own" on public.reminder_logs
  for select using (auth.uid() = user_id);

-- Policies für share_links: Besitzer verwaltet eigene Links
create policy "share_links_all_own" on public.share_links
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- Policies für share_link_items: Besitzer verwaltet verknüpfte Ideen
create policy "share_link_items_all_own" on public.share_link_items
  for all using (
    exists (
      select 1 from public.share_links sl
      where sl.id = share_link_id and sl.user_id = auth.uid()
    )
  )
  with check (
    exists (
      select 1 from public.share_links sl
      where sl.id = share_link_id and sl.user_id = auth.uid()
    )
  );
