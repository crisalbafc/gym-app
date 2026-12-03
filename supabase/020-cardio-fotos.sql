-- =====================================================================
-- GymLog: fotos de las sesiones de CARDIO (carrera, bici…)
-- Igual que las de los entrenos de pesas: privadas o compartidas con tu grupo.
-- Necesita 002-fotos.sql y 018-cardio.sql. Solo base personal.
-- Pega este archivo en Supabase > SQL Editor > New query > Run.
-- Se puede ejecutar más de una vez sin problema.
-- =====================================================================

alter table public.cardio_sessions add column if not exists photo_path text;
alter table public.cardio_sessions add column if not exists photo_shared boolean not null default true;

-- ¿Puedo ver esta foto? Ahora también mira las de cardio.
-- (Si existe el módulo de entrenador, se mantiene su permiso para las de pesas.)
do $$
begin
  if exists (select 1 from pg_proc where proname = 'coach_sees') then
    execute $f$
      create or replace function public.can_see_photo(p_path text)
      returns boolean language sql security definer stable set search_path = public as $b$
        select exists (
          select 1 from workouts w
          join group_members b on b.user_id = w.user_id
          join group_members a on a.group_id = b.group_id and a.user_id = auth.uid()
          where w.photo_path = p_path and w.photo_shared
        ) or exists (
          select 1 from cardio_sessions c
          join group_members b on b.user_id = c.user_id
          join group_members a on a.group_id = b.group_id and a.user_id = auth.uid()
          where c.photo_path = p_path and c.photo_shared
        ) or exists (
          select 1 from workouts w
          where w.photo_path = p_path and public.coach_sees(w.user_id, 'photos')
        )
      $b$
    $f$;
  else
    execute $f$
      create or replace function public.can_see_photo(p_path text)
      returns boolean language sql security definer stable set search_path = public as $b$
        select exists (
          select 1 from workouts w
          join group_members b on b.user_id = w.user_id
          join group_members a on a.group_id = b.group_id and a.user_id = auth.uid()
          where w.photo_path = p_path and w.photo_shared
        ) or exists (
          select 1 from cardio_sessions c
          join group_members b on b.user_id = c.user_id
          join group_members a on a.group_id = b.group_id and a.user_id = auth.uid()
          where c.photo_path = p_path and c.photo_shared
        )
      $b$
    $f$;
  end if;
end $$;

-- Fotos recientes del grupo: entrenos de pesas + sesiones de cardio
drop function if exists public.group_photo_feed(uuid);
create or replace function public.group_photo_feed(p_group uuid default null)
returns table (workout_id uuid, display_name text, workout_name text, started_at timestamptz,
               photo_path text, sets int, volume numeric, is_me boolean,
               is_cardio boolean, cardio_km numeric, cardio_secs int)
language sql security definer stable set search_path = public as $$
  select * from (
    select w.id, p.display_name, w.name, w.started_at, w.photo_path,
      (select count(*)::int from workout_sets s where s.workout_id = w.id),
      (select coalesce(sum(s.weight * s.reps), 0) from workout_sets s where s.workout_id = w.id),
      w.user_id = auth.uid(),
      false, null::numeric, null::int
    from workouts w
    join public.my_mates(p_group) m on m.uid = w.user_id
    join profiles p on p.id = w.user_id
    where w.photo_path is not null and (w.photo_shared or w.user_id = auth.uid())
    union all
    select c.id, p.display_name,
      case c.sport when 'correr' then 'Carrera' when 'ciclismo' then 'Ciclismo' else 'Cardio' end,
      case when c.day = c.created_at::date then c.created_at else c.day::timestamptz + interval '12 hours' end,
      c.photo_path,
      0, 0::numeric,
      c.user_id = auth.uid(),
      true, c.distance_km, c.duration_s
    from cardio_sessions c
    join public.my_mates(p_group) m on m.uid = c.user_id
    join profiles p on p.id = c.user_id
    where c.photo_path is not null and (c.photo_shared or c.user_id = auth.uid())
  ) t
  order by 4 desc
  limit 30
$$;

grant execute on function public.can_see_photo(text), public.group_photo_feed(uuid) to authenticated;
