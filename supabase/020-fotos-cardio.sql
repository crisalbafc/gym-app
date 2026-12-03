-- =====================================================================
-- GymLog: foto en las sesiones de cardio (carrera, bici…)
-- Pega este archivo en Supabase > SQL Editor > New query > Run (base PERSONAL).
-- Usa la misma carpeta privada de fotos de los entrenos. Se puede ejecutar más de una vez.
-- =====================================================================

alter table public.cardio_sessions add column if not exists photo_path text;
