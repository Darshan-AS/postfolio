-- Remote release configuration for Postfolio (soft update, force update,
-- and maintenance mode) without adding any Firebase Remote Config dependency.

create table if not exists public.app_release_config (
  platform text primary key,
  min_version text not null default '0.0.0',
  latest_version text not null default '3.0.0',
  store_url text,
  maintenance_mode boolean not null default false,
  maintenance_message text,
  updated_at timestamptz not null default now()
);

alter table public.app_release_config enable row level security;

drop policy if exists "Public read app release config" on public.app_release_config;
create policy "Public read app release config"
  on public.app_release_config
  for select
  to anon, authenticated
  using (true);

insert into public.app_release_config (platform, min_version, latest_version, store_url)
values
  ('android', '0.0.0', '3.0.0', 'https://play.google.com/store/apps/details?id=dev.darshanas.postfolio'),
  ('ios', '0.0.0', '3.0.0', null),
  ('web', '0.0.0', '3.0.0', 'https://postfolio.darshanas.dev'),
  ('macos', '0.0.0', '3.0.0', null),
  ('windows', '0.0.0', '3.0.0', null),
  ('linux', '0.0.0', '3.0.0', null)
on conflict (platform) do nothing;
