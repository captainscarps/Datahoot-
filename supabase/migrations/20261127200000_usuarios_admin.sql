-- =====================================================================
-- Datahoot! — área de administração de usuários
-- Cole no SQL Editor do Supabase e clique em "Run" (pode rodar de novo).
--
-- Só entra no app quem está na tabela "apresentadores".
-- Contas criadas fora do app (cadastro público) não têm acesso a nada.
-- =====================================================================

create table if not exists public.apresentadores (
  user_id     uuid primary key references auth.users(id) on delete cascade,
  email       text not null,
  nome        text check (nome is null or char_length(nome) <= 60),
  papel       text not null default 'apresentador' check (papel in ('admin','apresentador')),
  created_at  timestamptz not null default now()
);

-- Funções de permissão (security definer para não cair em recursão de RLS)
create or replace function public.qav_is_apresentador() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.apresentadores where user_id = auth.uid());
$$;

create or replace function public.qav_is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.apresentadores where user_id = auth.uid() and papel = 'admin');
$$;

-- Quem já existia em Authentication → Users vira administrador
insert into public.apresentadores (user_id, email, papel)
select id, email, 'admin' from auth.users where email is not null
on conflict (user_id) do nothing;

-- ---------- RLS da lista de acesso ----------
alter table public.apresentadores enable row level security;
drop policy if exists qav_apres_ver     on public.apresentadores;
drop policy if exists qav_apres_inserir on public.apresentadores;
drop policy if exists qav_apres_alterar on public.apresentadores;
drop policy if exists qav_apres_remover on public.apresentadores;
create policy qav_apres_ver     on public.apresentadores for select to authenticated using (public.qav_is_admin() or user_id = auth.uid());
create policy qav_apres_inserir on public.apresentadores for insert to authenticated with check (public.qav_is_admin());
create policy qav_apres_alterar on public.apresentadores for update to authenticated using (public.qav_is_admin() and user_id <> auth.uid()) with check (public.qav_is_admin());
create policy qav_apres_remover on public.apresentadores for delete to authenticated using (public.qav_is_admin() and user_id <> auth.uid());
grant select, insert, update, delete on public.apresentadores to authenticated;

-- ---------- Reescreve as permissões das tabelas do jogo ----------
-- Antes: qualquer usuário logado. Agora: só quem está na lista de acesso.
drop policy if exists qav_admin_quizzes   on public.quizzes;
drop policy if exists qav_admin_perguntas on public.perguntas;
drop policy if exists qav_admin_sessoes   on public.sessoes;
drop policy if exists qav_admin_jogadores on public.jogadores;
drop policy if exists qav_admin_respostas on public.respostas;
create policy qav_admin_quizzes   on public.quizzes   for all to authenticated using (public.qav_is_apresentador()) with check (public.qav_is_apresentador());
create policy qav_admin_perguntas on public.perguntas for all to authenticated using (public.qav_is_apresentador()) with check (public.qav_is_apresentador());
create policy qav_admin_sessoes   on public.sessoes   for all to authenticated using (public.qav_is_apresentador()) with check (public.qav_is_apresentador());
create policy qav_admin_jogadores on public.jogadores for all to authenticated using (public.qav_is_apresentador()) with check (public.qav_is_apresentador());
create policy qav_admin_respostas on public.respostas for all to authenticated using (public.qav_is_apresentador()) with check (public.qav_is_apresentador());

-- Participantes: valem para visitantes (anon) e para quem estiver logado sem ser apresentador
drop policy if exists qav_anon_ver_sessoes   on public.sessoes;
drop policy if exists qav_anon_ver_jogadores on public.jogadores;
drop policy if exists qav_anon_entrar        on public.jogadores;
drop policy if exists qav_anon_responder     on public.respostas;
create policy qav_anon_ver_sessoes   on public.sessoes   for select to anon, authenticated using (true);
create policy qav_anon_ver_jogadores on public.jogadores for select to anon, authenticated using (true);
create policy qav_anon_entrar        on public.jogadores for insert to anon, authenticated
  with check (exists (select 1 from public.sessoes s where s.id = sessao_id and s.estado <> 'final'));
create policy qav_anon_responder     on public.respostas for insert to anon, authenticated with check (true);

-- ---------- Funções que só o administrador pode chamar ----------

-- Troca a senha de um usuário da lista
create or replace function public.qav_definir_senha(p_user uuid, p_senha text) returns void
language plpgsql security definer set search_path = public, extensions as $$
begin
  if not public.qav_is_admin() then raise exception 'Apenas administradores podem fazer isso'; end if;
  if p_senha is null or char_length(p_senha) < 6 then raise exception 'A senha precisa ter pelo menos 6 caracteres'; end if;
  if not exists (select 1 from public.apresentadores where user_id = p_user) then raise exception 'Usuário não encontrado'; end if;
  update auth.users
     set encrypted_password = crypt(p_senha, gen_salt('bf')),
         email_confirmed_at = coalesce(email_confirmed_at, now()),
         updated_at = now()
   where id = p_user;
end $$;

-- Dá acesso a uma conta que já existe em Authentication → Users
create or replace function public.qav_dar_acesso(p_email text, p_papel text, p_nome text) returns uuid
language plpgsql security definer set search_path = public, extensions as $$
declare uid uuid;
begin
  if not public.qav_is_admin() then raise exception 'Apenas administradores podem fazer isso'; end if;
  if p_papel not in ('admin','apresentador') then raise exception 'Perfil inválido'; end if;
  select id into uid from auth.users where lower(email) = lower(btrim(p_email));
  if uid is null then raise exception 'Conta não encontrada'; end if;
  update auth.users set email_confirmed_at = coalesce(email_confirmed_at, now()) where id = uid;
  insert into public.apresentadores (user_id, email, nome, papel)
  values (uid, lower(btrim(p_email)), nullif(btrim(p_nome), ''), p_papel)
  on conflict (user_id) do update set papel = excluded.papel, nome = coalesce(excluded.nome, public.apresentadores.nome);
  return uid;
end $$;

revoke execute on function public.qav_definir_senha(uuid, text)    from public, anon;
revoke execute on function public.qav_dar_acesso(text, text, text) from public, anon;
grant  execute on function public.qav_definir_senha(uuid, text)    to authenticated;
grant  execute on function public.qav_dar_acesso(text, text, text) to authenticated;
grant  execute on function public.qav_is_admin()        to anon, authenticated;
grant  execute on function public.qav_is_apresentador() to anon, authenticated;
