-- =====================================================================
-- Datahoot! — modo anônimo
-- Cole no SQL Editor do Supabase e clique em "Run" (pode rodar de novo).
--
-- quizzes.anonimo: opção marcada no cadastro do quiz
-- sessoes.anonimo: copiada na hora de apresentar (os celulares leem daqui
--                  para entrar sem pedir nome)
-- =====================================================================

alter table public.quizzes add column if not exists anonimo boolean not null default false;
alter table public.sessoes add column if not exists anonimo boolean not null default false;
