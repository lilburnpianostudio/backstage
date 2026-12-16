-- Journey — Supabase schema (DRAFT, J0). Not applied anywhere yet.
-- Run in Supabase SQL editor on a fresh project.
--
-- Access model (enforced by Row Level Security, not by the app):
--   teacher : read + write everything
--   parent  : read rows for students in their own family; no writes (v1)
--   anyone else (incl. signed-in users with no profile): nothing

-- ---------- Curriculum ----------

create table public.tracks (
  id         uuid primary key default gen_random_uuid(),
  slug       text unique not null,             -- e.g. 'core-piano'
  name       text not null,
  active     boolean not null default true,
  created_at timestamptz not null default now()
);

create table public.levels (
  id         uuid primary key default gen_random_uuid(),
  track_id   uuid not null references public.tracks(id) on delete cascade,
  position   int  not null,                    -- 1, 2, 3 … order on the path
  name       text not null,
  unique (track_id, position)
);

create table public.skills (
  id          uuid primary key default gen_random_uuid(),
  level_id    uuid not null references public.levels(id) on delete cascade,
  position    int  not null,
  name        text not null,
  description text,
  icon        text,                            -- emoji or icon key
  unique (level_id, position)
);

-- ---------- People ----------

create table public.families (
  id           uuid primary key default gen_random_uuid(),
  display_name text not null,                  -- e.g. 'The Smiths'
  created_at   timestamptz not null default now()
);

-- One row per auth user. Created by the teacher when inviting a parent.
create table public.profiles (
  user_id      uuid primary key references auth.users(id) on delete cascade,
  role         text not null check (role in ('parent', 'teacher')),
  family_id    uuid references public.families(id) on delete set null,
  display_name text,
  check (role = 'teacher' or family_id is not null)   -- parents must belong to a family
);

-- COPPA: first name + avatar only. No DOB, photos, school.
create table public.students (
  id         uuid primary key default gen_random_uuid(),
  family_id  uuid not null references public.families(id) on delete cascade,
  first_name text not null,
  avatar     text,
  active     boolean not null default true,
  created_at timestamptz not null default now()
);

create table public.enrollments (
  student_id       uuid not null references public.students(id) on delete cascade,
  track_id         uuid not null references public.tracks(id)   on delete restrict,
  current_level_id uuid references public.levels(id) on delete set null,
  started_on       date not null default current_date,
  primary key (student_id, track_id)
);

-- ---------- Journey data ----------

create table public.skill_progress (
  student_id uuid not null references public.students(id) on delete cascade,
  skill_id   uuid not null references public.skills(id)   on delete cascade,
  state      text not null default 'locked'
             check (state in ('locked', 'unlocked', 'mastered')),
  updated_at timestamptz not null default now(),
  primary key (student_id, skill_id)
);

create table public.goals (
  id          uuid primary key default gen_random_uuid(),
  student_id  uuid not null references public.students(id) on delete cascade,
  title       text not null,
  target_date date,
  status      text not null default 'active'
              check (status in ('active', 'achieved', 'dropped')),
  created_at  timestamptz not null default now()
);

create table public.exercises (
  id          uuid primary key default gen_random_uuid(),
  student_id  uuid not null references public.students(id) on delete cascade,
  skill_id    uuid references public.skills(id) on delete set null,
  title       text not null,
  notes       text,
  assigned_on date not null default current_date,
  due_on      date,
  done_at     timestamptz
);

create table public.rewards (
  id         uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students(id) on delete cascade,
  title      text not null,
  reason     text,
  earned_on  date not null default current_date
);

create index on public.students       (family_id);
create index on public.skill_progress (student_id);
create index on public.goals          (student_id);
create index on public.exercises      (student_id, assigned_on desc);
create index on public.rewards        (student_id, earned_on desc);

-- ---------- Access helpers ----------
-- SECURITY DEFINER so policies can read profiles without recursing into
-- profiles' own RLS. search_path pinned to prevent hijacking.

create or replace function public.is_teacher()
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from profiles where user_id = auth.uid() and role = 'teacher');
$$;

create or replace function public.my_family_id()
returns uuid language sql stable security definer set search_path = public as $$
  select family_id from profiles where user_id = auth.uid() and role = 'parent';
$$;

create or replace function public.can_see_student(s uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select public.is_teacher()
      or exists (select 1 from students where id = s and family_id = public.my_family_id());
$$;

revoke execute on function public.is_teacher(), public.my_family_id(), public.can_see_student(uuid) from anon;

-- ---------- Row Level Security ----------

alter table public.tracks         enable row level security;
alter table public.levels         enable row level security;
alter table public.skills         enable row level security;
alter table public.families       enable row level security;
alter table public.profiles       enable row level security;
alter table public.students       enable row level security;
alter table public.enrollments    enable row level security;
alter table public.skill_progress enable row level security;
alter table public.goals          enable row level security;
alter table public.exercises      enable row level security;
alter table public.rewards        enable row level security;

-- Curriculum: any signed-in user can read; teacher writes.
create policy curriculum_read on public.tracks for select to authenticated using (true);
create policy curriculum_read on public.levels for select to authenticated using (true);
create policy curriculum_read on public.skills for select to authenticated using (true);
create policy teacher_all on public.tracks for all to authenticated using (public.is_teacher()) with check (public.is_teacher());
create policy teacher_all on public.levels for all to authenticated using (public.is_teacher()) with check (public.is_teacher());
create policy teacher_all on public.skills for all to authenticated using (public.is_teacher()) with check (public.is_teacher());

-- Families / profiles: parent reads own; teacher everything.
create policy own_family on public.families for select to authenticated using (id = public.my_family_id());
create policy teacher_all on public.families for all to authenticated using (public.is_teacher()) with check (public.is_teacher());
create policy own_profile on public.profiles for select to authenticated using (user_id = auth.uid());
create policy teacher_all on public.profiles for all to authenticated using (public.is_teacher()) with check (public.is_teacher());

-- Students: parent reads own family's kids.
create policy own_students on public.students for select to authenticated using (family_id = public.my_family_id());
create policy teacher_all on public.students for all to authenticated using (public.is_teacher()) with check (public.is_teacher());

-- Per-student tables: same rule for each.
create policy read_own on public.enrollments    for select to authenticated using (public.can_see_student(student_id));
create policy read_own on public.skill_progress for select to authenticated using (public.can_see_student(student_id));
create policy read_own on public.goals          for select to authenticated using (public.can_see_student(student_id));
create policy read_own on public.exercises      for select to authenticated using (public.can_see_student(student_id));
create policy read_own on public.rewards        for select to authenticated using (public.can_see_student(student_id));
create policy teacher_all on public.enrollments    for all to authenticated using (public.is_teacher()) with check (public.is_teacher());
create policy teacher_all on public.skill_progress for all to authenticated using (public.is_teacher()) with check (public.is_teacher());
create policy teacher_all on public.goals          for all to authenticated using (public.is_teacher()) with check (public.is_teacher());
create policy teacher_all on public.exercises      for all to authenticated using (public.is_teacher()) with check (public.is_teacher());
create policy teacher_all on public.rewards        for all to authenticated using (public.is_teacher()) with check (public.is_teacher());
