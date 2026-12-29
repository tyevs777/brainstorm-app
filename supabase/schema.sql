-- BrainStorm — Supabase schema
-- Run this in your Supabase SQL editor (Dashboard → SQL Editor → New query)

-- ── Enable UUID extension ──────────────────────────────────────────────────
create extension if not exists "pgcrypto";

-- ── brainstorms ───────────────────────────────────────────────────────────
-- One row per complete "Grill Me" session. answers holds every step's picks.
create table if not exists brainstorms (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid references auth.users(id) on delete cascade,
  title       text not null default 'Untitled Brain',
  answers     jsonb not null default '{}',
  is_public   boolean not null default false,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

-- ── nodes ─────────────────────────────────────────────────────────────────
-- One row per node on the brain canvas.
create type node_type as enum ('core','feature','audience','forked','custom');

create table if not exists nodes (
  id          uuid primary key default gen_random_uuid(),
  storm_id    uuid not null references brainstorms(id) on delete cascade,
  parent_id   uuid references nodes(id) on delete set null,
  label       text not null,
  sublabel    text,
  type        node_type not null default 'feature',
  x           float not null default 0,
  y           float not null default 0,
  radius      float not null default 28,
  data        jsonb not null default '{}',
  created_at  timestamptz not null default now()
);

-- ── edges ─────────────────────────────────────────────────────────────────
create table if not exists edges (
  id          uuid primary key default gen_random_uuid(),
  storm_id    uuid not null references brainstorms(id) on delete cascade,
  from_node   uuid not null references nodes(id) on delete cascade,
  to_node     uuid not null references nodes(id) on delete cascade,
  strength    float not null default 0.04,
  dashed      boolean not null default false,
  created_at  timestamptz not null default now()
);

-- ── question_bank ─────────────────────────────────────────────────────────
-- Drives the Grill Me UI dynamically instead of hardcoded HTML.
create type input_type as enum ('chip_single','chip_multi','radio_card','dropdown');

create table if not exists question_bank (
  id             uuid primary key default gen_random_uuid(),
  step           int not null,
  question       text not null,
  subtext        text,
  input_type     input_type not null default 'chip_single',
  options        jsonb not null default '[]',
  -- context_filter: only show this question when a previous answer matches.
  -- e.g. {"idea": ["ecommerce","marketplace"]} 
  context_filter jsonb,
  active         boolean not null default true,
  sort_order     int not null default 0
);

-- ── Seed question_bank ────────────────────────────────────────────────────
insert into question_bank (step, question, subtext, input_type, options, sort_order) values
(0, 'What are you building?', 'Pick the closest match — we''ll refine it next.', 'chip_single', '[
  {"value":"ecommerce","label":"🛒 E-commerce Site"},
  {"value":"saas","label":"☁️ SaaS Product"},
  {"value":"mobile","label":"📱 Mobile App"},
  {"value":"content","label":"📰 Content / Blog"},
  {"value":"marketplace","label":"🏪 Marketplace"},
  {"value":"tool","label":"🔧 Internal Tool"},
  {"value":"game","label":"🎮 Game"},
  {"value":"community","label":"👥 Community Platform"},
  {"value":"ai","label":"🤖 AI-Powered App"},
  {"value":"other","label":"✨ Something Else"}
]', 0),

(1, 'Who is your main audience?', 'Choose all that apply.', 'chip_multi', '[
  {"value":"consumers","label":"🙋 Everyday consumers"},
  {"value":"smb","label":"🏢 Small businesses"},
  {"value":"enterprise","label":"🏦 Enterprise / B2B"},
  {"value":"creators","label":"🎨 Creators / Artists"},
  {"value":"devs","label":"💻 Developers"},
  {"value":"niche","label":"🎯 Niche hobbyists"},
  {"value":"kids","label":"🧒 Families / Kids"},
  {"value":"healthcare","label":"🏥 Healthcare"},
  {"value":"edu","label":"📚 Students / Educators"}
]', 1),

(2, 'What''s your tech comfort level?', null, 'radio_card', '[
  {"value":"nocode","label":"🧩 No Code","desc":"Webflow, Shopify, Squarespace — drag and done."},
  {"value":"lowcode","label":"🔌 Low Code","desc":"Bubble, Retool, Glide — logic without full coding."},
  {"value":"frontend","label":"🎨 Frontend Dev","desc":"React / Vue / Svelte — I write JS but want a backend service."},
  {"value":"fullstack","label":"🚀 Full-Stack","desc":"Node, Python, Go, SQL — I own the whole thing."}
]', 2),

(3, 'What must it do on day one?', 'Pick your top features — 3 or more.', 'chip_multi', '[
  {"value":"auth","label":"🔑 User accounts / login"},
  {"value":"payments","label":"💳 Payments"},
  {"value":"search","label":"🔍 Search"},
  {"value":"notifications","label":"🔔 Notifications"},
  {"value":"analytics","label":"📊 Analytics dashboard"},
  {"value":"cms","label":"📝 Content management"},
  {"value":"api","label":"🔗 Public API"},
  {"value":"ai","label":"🤖 AI features"},
  {"value":"collab","label":"👥 Real-time collab"},
  {"value":"mobile","label":"📱 Mobile-first"},
  {"value":"offline","label":"📶 Offline mode"},
  {"value":"multilang","label":"🌍 Multi-language"}
]', 3),

(4, 'What''s your launch window?', null, 'dropdown', '[
  {"value":"asap","label":"🚀 ASAP — ship a rough version fast"},
  {"value":"1month","label":"📅 1 month — a focused sprint"},
  {"value":"3months","label":"🗓 3 months — proper MVP"},
  {"value":"6months","label":"🏗 6 months — build it right"},
  {"value":"year","label":"🌱 1 year+ — long-term product"},
  {"value":"exploring","label":"🧭 Just exploring ideas for now"}
]', 4),

(5, 'What''s the ONE thing it must nail?', 'This becomes your brain''s core idea.', 'radio_card', '[
  {"value":"speed","label":"⚡ Speed","desc":"Faster than anything else out there."},
  {"value":"ux","label":"✨ Experience","desc":"So good it feels like magic."},
  {"value":"price","label":"💰 Price","desc":"The cheapest or the most honest value."},
  {"value":"trust","label":"🛡 Trust & Safety","desc":"The one they know won''t let them down."},
  {"value":"community","label":"🌟 Community","desc":"The place people come back to for each other."}
]', 5);

-- ── Indexes ───────────────────────────────────────────────────────────────
create index if not exists idx_nodes_storm     on nodes(storm_id);
create index if not exists idx_edges_storm     on edges(storm_id);
create index if not exists idx_edges_from      on edges(from_node);
create index if not exists idx_edges_to        on edges(to_node);
create index if not exists idx_questions_step  on question_bank(step, sort_order);

-- ── updated_at trigger ────────────────────────────────────────────────────
create or replace function set_updated_at()
returns trigger language plpgsql as $$
begin new.updated_at = now(); return new; end;
$$;

create trigger brainstorms_updated_at
  before update on brainstorms
  for each row execute function set_updated_at();

-- ── Row-Level Security ────────────────────────────────────────────────────
alter table brainstorms  enable row level security;
alter table nodes        enable row level security;
alter table edges        enable row level security;
alter table question_bank enable row level security;

-- Users see only their own brainstorms
create policy "own brainstorms"
  on brainstorms for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Nodes and edges inherit visibility through storm ownership
create policy "own nodes"
  on nodes for all
  using (exists (
    select 1 from brainstorms b
    where b.id = nodes.storm_id and b.user_id = auth.uid()
  ));

create policy "own edges"
  on edges for all
  using (exists (
    select 1 from brainstorms b
    where b.id = edges.storm_id and b.user_id = auth.uid()
  ));

-- Public read policy for shared brains (anon can read is_public=true rows)
create policy "public shared brainstorms"
  on brainstorms for select
  using (is_public = true);

create policy "public shared nodes"
  on nodes for select
  using (exists (
    select 1 from brainstorms b
    where b.id = nodes.storm_id and b.is_public = true
  ));

create policy "public shared edges"
  on edges for select
  using (exists (
    select 1 from brainstorms b
    where b.id = edges.storm_id and b.is_public = true
  ));

-- If adding to an existing database, run this migration first:
-- alter table brainstorms add column if not exists is_public boolean not null default false;

