-- =====================================================================
-- Datahoot (Quiz ao Vivo) — schema do Supabase
-- Aplicado automaticamente pela integração GitHub do Supabase a cada push na main.
-- Também pode ser colado no SQL Editor; é idempotente (pode rodar de novo).
-- =====================================================================

create extension if not exists pgcrypto;

-- ---------- Tabelas ----------

create table if not exists public.quizzes (
  id          uuid primary key default gen_random_uuid(),
  titulo      text not null check (char_length(titulo) between 1 and 120),
  descricao   text,
  criado_por  uuid default auth.uid(),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create table if not exists public.perguntas (
  id       uuid primary key default gen_random_uuid(),
  quiz_id  uuid not null references public.quizzes(id) on delete cascade,
  ordem    int  not null default 0,
  texto    text not null,
  opcoes   jsonb not null check (jsonb_typeof(opcoes) = 'array' and jsonb_array_length(opcoes) between 2 and 4),
  correta  int  not null,
  tempo    int  not null default 20 check (tempo between 5 and 300),
  constraint correta_valida check (correta >= 0 and correta < jsonb_array_length(opcoes))
);
create index if not exists perguntas_quiz_idx on public.perguntas (quiz_id, ordem);

create table if not exists public.sessoes (
  id                    uuid primary key default gen_random_uuid(),
  quiz_id               uuid not null references public.quizzes(id) on delete cascade,
  pin                   text not null unique check (pin ~ '^[0-9]{6}$'),
  estado                text not null default 'lobby' check (estado in ('lobby','pergunta','resultado','final')),
  pergunta_indice       int  not null default -1,
  pergunta_id           uuid references public.perguntas(id) on delete set null,
  pergunta_atual        jsonb,          -- o que os celulares enxergam (sem gabarito até o resultado)
  pergunta_iniciada_em  timestamptz,    -- definido pelo servidor (trigger)
  criado_por            uuid default auth.uid(),
  created_at            timestamptz not null default now()
);

create table if not exists public.jogadores (
  id          uuid primary key default gen_random_uuid(),
  sessao_id   uuid not null references public.sessoes(id) on delete cascade,
  nome        text not null check (char_length(btrim(nome)) between 1 and 20),
  pontos      int  not null default 0,
  acertos     int  not null default 0,
  created_at  timestamptz not null default now()
);
create unique index if not exists jogadores_nome_unico on public.jogadores (sessao_id, lower(btrim(nome)));

create table if not exists public.respostas (
  id           uuid primary key default gen_random_uuid(),
  sessao_id    uuid not null references public.sessoes(id) on delete cascade,
  pergunta_id  uuid not null references public.perguntas(id) on delete cascade,
  jogador_id   uuid not null references public.jogadores(id) on delete cascade,
  opcao        int  not null check (opcao between 0 and 3),
  correta      boolean not null default false,
  pontos       int  not null default 0,
  tempo_ms     int,
  created_at   timestamptz not null default now(),
  unique (jogador_id, pergunta_id)
);
create index if not exists respostas_sessao_idx on public.respostas (sessao_id, pergunta_id);

-- ---------- Triggers (regras que o celular não consegue burlar) ----------

-- Marca a hora de início da pergunta com o relógio do servidor
create or replace function public.qav_sessao_before_update() returns trigger
language plpgsql as $$
begin
  if new.pergunta_id is distinct from old.pergunta_id then
    new.pergunta_iniciada_em := now();
  end if;
  return new;
end $$;
drop trigger if exists trg_qav_sessao_before_update on public.sessoes;
create trigger trg_qav_sessao_before_update before update on public.sessoes
  for each row execute function public.qav_sessao_before_update();

-- Jogador sempre entra com 0 pontos e nome limpo
create or replace function public.qav_jogador_before_insert() returns trigger
language plpgsql as $$
begin
  new.nome := btrim(regexp_replace(new.nome, '\s+', ' ', 'g'));
  new.pontos := 0;
  new.acertos := 0;
  new.created_at := now();
  return new;
end $$;
drop trigger if exists trg_qav_jogador_before_insert on public.jogadores;
create trigger trg_qav_jogador_before_insert before insert on public.jogadores
  for each row execute function public.qav_jogador_before_insert();

-- Valida a resposta e calcula pontos no servidor
-- (acerto vale de 1000 a 500 pontos, conforme a rapidez; erro vale 0)
create or replace function public.qav_processar_resposta() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  s   public.sessoes%rowtype;
  p   public.perguntas%rowtype;
  dec numeric;
begin
  select * into s from public.sessoes where id = new.sessao_id;
  if not found or s.estado <> 'pergunta' or s.pergunta_id is distinct from new.pergunta_id then
    raise exception 'Pergunta encerrada';
  end if;
  if not exists (select 1 from public.jogadores j where j.id = new.jogador_id and j.sessao_id = new.sessao_id) then
    raise exception 'Jogador inválido';
  end if;
  select * into p from public.perguntas where id = new.pergunta_id;
  if not found then raise exception 'Pergunta encerrada'; end if;

  dec := extract(epoch from (clock_timestamp() - s.pergunta_iniciada_em));
  if dec > p.tempo + 2 then           -- 2s de tolerância para a rede
    raise exception 'Tempo esgotado';
  end if;
  if new.opcao >= jsonb_array_length(p.opcoes) then
    raise exception 'Alternativa inválida';
  end if;

  new.correta    := (new.opcao = p.correta);
  new.tempo_ms   := greatest(0, round(dec * 1000))::int;
  new.pontos     := case when new.correta
                      then round(1000 - 500 * least(greatest(dec / p.tempo, 0), 1))::int
                      else 0 end;
  new.created_at := now();
  return new;
end $$;
drop trigger if exists trg_qav_processar_resposta on public.respostas;
create trigger trg_qav_processar_resposta before insert on public.respostas
  for each row execute function public.qav_processar_resposta();

-- Soma os pontos no placar do jogador
create or replace function public.qav_somar_pontos() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  update public.jogadores
     set pontos  = pontos + new.pontos,
         acertos = acertos + (case when new.correta then 1 else 0 end)
   where id = new.jogador_id;
  return null;
end $$;
drop trigger if exists trg_qav_somar_pontos on public.respostas;
create trigger trg_qav_somar_pontos after insert on public.respostas
  for each row execute function public.qav_somar_pontos();

-- ---------- Segurança (RLS) ----------
-- Usuário logado (apresentador) = acesso total.
-- Participante (anônimo) = só vê sessões e placar, entra na sala e envia resposta.
-- O gabarito (tabela perguntas) e as respostas dos outros ficam invisíveis para ele.

alter table public.quizzes   enable row level security;
alter table public.perguntas enable row level security;
alter table public.sessoes   enable row level security;
alter table public.jogadores enable row level security;
alter table public.respostas enable row level security;

drop policy if exists qav_admin_quizzes   on public.quizzes;
drop policy if exists qav_admin_perguntas on public.perguntas;
drop policy if exists qav_admin_sessoes   on public.sessoes;
drop policy if exists qav_admin_jogadores on public.jogadores;
drop policy if exists qav_admin_respostas on public.respostas;
create policy qav_admin_quizzes   on public.quizzes   for all to authenticated using (true) with check (true);
create policy qav_admin_perguntas on public.perguntas for all to authenticated using (true) with check (true);
create policy qav_admin_sessoes   on public.sessoes   for all to authenticated using (true) with check (true);
create policy qav_admin_jogadores on public.jogadores for all to authenticated using (true) with check (true);
create policy qav_admin_respostas on public.respostas for all to authenticated using (true) with check (true);

drop policy if exists qav_anon_ver_sessoes   on public.sessoes;
drop policy if exists qav_anon_ver_jogadores on public.jogadores;
drop policy if exists qav_anon_entrar        on public.jogadores;
drop policy if exists qav_anon_responder     on public.respostas;
create policy qav_anon_ver_sessoes   on public.sessoes   for select to anon using (true);
create policy qav_anon_ver_jogadores on public.jogadores for select to anon using (true);
create policy qav_anon_entrar        on public.jogadores for insert to anon
  with check (exists (select 1 from public.sessoes s where s.id = sessao_id and s.estado <> 'final'));
create policy qav_anon_responder     on public.respostas for insert to anon with check (true); -- o trigger valida

grant usage on schema public to anon, authenticated;
grant select on public.sessoes, public.jogadores to anon;
grant insert on public.jogadores, public.respostas to anon;
grant select, insert, update, delete on public.quizzes, public.perguntas, public.sessoes, public.jogadores, public.respostas to authenticated;

-- ---------- Realtime ----------
do $$
begin
  begin alter publication supabase_realtime add table public.sessoes;   exception when duplicate_object then null; end;
  begin alter publication supabase_realtime add table public.jogadores; exception when duplicate_object then null; end;
  begin alter publication supabase_realtime add table public.respostas; exception when duplicate_object then null; end;
end $$;
