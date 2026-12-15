-- =============================================================================
-- Repara Aí — painel administrativo
-- Catálogo de serviços, atendimento de suporte, registro anônimo de uso do app
-- e as funções de leitura do dashboard (só administradores).
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. CATÁLOGO DE SERVIÇOS
-- Serviços que a plataforma aceita em cada categoria (ex.: Elétrica >
-- Instalação de tomadas). O app usa como sugestão no cadastro do prestador.
-- -----------------------------------------------------------------------------
create table public.servicos (
  id           integer generated always as identity primary key,
  categoria_id smallint not null references public.categorias (id) on delete cascade,
  nome         text not null check (char_length(btrim(nome)) between 2 and 60),
  descricao    text check (descricao is null or char_length(descricao) <= 200),
  ativo        boolean not null default true,
  ordem        smallint not null default 100,
  criado_em    timestamptz not null default now(),
  unique (categoria_id, nome)
);
create index servicos_categoria_idx on public.servicos (categoria_id, ordem);

alter table public.servicos enable row level security;
create policy servicos_leitura on public.servicos
  for select to anon, authenticated using (ativo or (select public.is_admin()));
create policy servicos_admin on public.servicos
  for all to authenticated using ((select public.is_admin())) with check ((select public.is_admin()));

revoke all on public.servicos from anon, authenticated;
grant select on public.servicos to anon, authenticated;
grant insert, update, delete on public.servicos to authenticated;

-- -----------------------------------------------------------------------------
-- 2. USO DO APP (anônimo)
-- O cliente não tem conta. Cada instalação gera um código aleatório
-- (dispositivo_id) que não identifica a pessoa. Não guardamos nome, telefone
-- nem localização do cliente.
-- -----------------------------------------------------------------------------
create type public.tipo_evento as enum (
  'ABERTURA_APP', 'BUSCA', 'FILTRO_CATEGORIA', 'VISUALIZACAO_PERFIL', 'CONTATO_WHATSAPP'
);

create table public.eventos_app (
  id             bigint generated always as identity primary key,
  tipo           public.tipo_evento not null,
  dispositivo_id uuid not null,
  plataforma     text check (plataforma in ('android', 'ios', 'web')),
  categoria_id   smallint references public.categorias (id) on delete set null,
  prestador_id   uuid references public.prestadores (id) on delete set null,
  termo_busca    text check (termo_busca is null or char_length(termo_busca) <= 80),
  criado_em      timestamptz not null default now()
);
create index eventos_criado_idx      on public.eventos_app (criado_em);
create index eventos_tipo_idx        on public.eventos_app (tipo, criado_em);
create index eventos_dispositivo_idx on public.eventos_app (dispositivo_id, criado_em);

alter table public.eventos_app enable row level security;
create policy eventos_admin on public.eventos_app
  for select to authenticated using ((select public.is_admin()));
revoke all on public.eventos_app from anon, authenticated;
grant select on public.eventos_app to authenticated;

-- Única porta de entrada dos eventos. Valida tudo e limita o volume por aparelho.
create function public.registrar_evento(
  p_tipo         public.tipo_evento,
  p_dispositivo  uuid,
  p_plataforma   text default null,
  p_categoria    text default null,  -- slug
  p_prestador    uuid default null,
  p_termo        text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_categoria smallint;
  v_prestador uuid;
begin
  if p_dispositivo is null then
    return;
  end if;

  -- No máximo 300 eventos por aparelho por hora: o resto é descartado em silêncio.
  if (select count(*) from public.eventos_app
       where dispositivo_id = p_dispositivo and criado_em > now() - interval '1 hour') >= 300 then
    return;
  end if;

  if p_prestador is not null then
    select p.id, p.categoria_id into v_prestador, v_categoria
      from public.prestadores p
     where p.id = p_prestador and p.status = 'APROVADO';
  end if;

  if v_categoria is null and p_categoria is not null then
    select c.id into v_categoria from public.categorias c where c.slug = p_categoria;
  end if;

  insert into public.eventos_app (tipo, dispositivo_id, plataforma, categoria_id, prestador_id, termo_busca)
  values (
    p_tipo,
    p_dispositivo,
    case when p_plataforma in ('android', 'ios', 'web') then p_plataforma end,
    v_categoria,
    v_prestador,
    case when p_tipo = 'BUSCA' then nullif(left(lower(btrim(p_termo)), 80), '') end
  );
end;
$$;

-- -----------------------------------------------------------------------------
-- 3. ATENDIMENTO DE SUPORTE
-- Clientes (sem conta) e prestadores abrem chamados pelo app: dúvidas,
-- problemas e denúncias de perfis. Os administradores respondem pelo painel.
-- -----------------------------------------------------------------------------
create type public.status_chamado    as enum ('ABERTO', 'EM_ATENDIMENTO', 'RESOLVIDO', 'FECHADO');
create type public.categoria_chamado as enum ('CADASTRO', 'DENUNCIA', 'DUVIDA', 'PROBLEMA_TECNICO', 'SUGESTAO', 'OUTRO');

create table public.chamados_suporte (
  id             bigint generated always as identity primary key,
  origem         text not null check (origem in ('CLIENTE', 'PRESTADOR')),
  user_id        uuid references auth.users (id) on delete set null,
  prestador_id   uuid references public.prestadores (id) on delete set null, -- quem abriu, ou o perfil denunciado
  dispositivo_id uuid,
  nome_contato   text check (nome_contato is null or char_length(nome_contato) <= 120),
  contato        text check (contato is null or char_length(contato) <= 120),  -- e-mail ou WhatsApp para retorno
  categoria      public.categoria_chamado not null,
  assunto        text not null check (char_length(btrim(assunto)) between 3 and 120),
  status         public.status_chamado not null default 'ABERTO',
  prioridade     text not null default 'NORMAL' check (prioridade in ('BAIXA', 'NORMAL', 'ALTA')),
  responsavel_id uuid references auth.users (id) on delete set null,
  criado_em      timestamptz not null default now(),
  atualizado_em  timestamptz not null default now(),
  resolvido_em   timestamptz
);
create index chamados_status_idx on public.chamados_suporte (status, atualizado_em desc);
create index chamados_user_idx   on public.chamados_suporte (user_id);

create table public.mensagens_suporte (
  id         bigint generated always as identity primary key,
  chamado_id bigint not null references public.chamados_suporte (id) on delete cascade,
  autor      text not null check (autor in ('USUARIO', 'ADMIN')),
  autor_id   uuid references auth.users (id) on delete set null,
  texto      text not null check (char_length(btrim(texto)) between 1 and 2000),
  criado_em  timestamptz not null default now()
);
create index mensagens_chamado_idx on public.mensagens_suporte (chamado_id, criado_em);

create function public.chamados_antes_atualizar()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.id := old.id;
  new.origem := old.origem;
  new.user_id := old.user_id;
  new.criado_em := old.criado_em;
  new.atualizado_em := now();
  if new.status is distinct from old.status then
    new.resolvido_em := case when new.status in ('RESOLVIDO', 'FECHADO') then now() end;
  end if;
  return new;
end;
$$;

create trigger chamados_antes_atualizar
  before update on public.chamados_suporte
  for each row execute function public.chamados_antes_atualizar();

-- Quem escreve a mensagem é decidido pelo banco, não pelo navegador.
create function public.mensagens_antes_inserir()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.autor_id  := auth.uid();
  new.autor     := case when public.is_admin() then 'ADMIN' else 'USUARIO' end;
  new.criado_em := now();
  return new;
end;
$$;

create function public.mensagens_depois_inserir()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.chamados_suporte
     set atualizado_em = now(),
         status = case when new.autor = 'ADMIN' and status = 'ABERTO' then 'EM_ATENDIMENTO'
                       when new.autor = 'USUARIO' and status = 'RESOLVIDO' then 'ABERTO'
                       else status end,
         responsavel_id = case when new.autor = 'ADMIN' then coalesce(responsavel_id, new.autor_id)
                               else responsavel_id end
   where id = new.chamado_id;
  return null;
end;
$$;

create trigger mensagens_antes_inserir
  before insert on public.mensagens_suporte
  for each row execute function public.mensagens_antes_inserir();
create trigger mensagens_depois_inserir
  after insert on public.mensagens_suporte
  for each row execute function public.mensagens_depois_inserir();

-- Abre um chamado pelo app, com ou sem login. Devolve o número do chamado.
create function public.abrir_chamado(
  p_categoria            public.categoria_chamado,
  p_assunto              text,
  p_mensagem             text,
  p_nome                 text default null,
  p_contato              text default null,
  p_dispositivo          uuid default null,
  p_prestador_denunciado uuid default null
)
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid       uuid := auth.uid();
  v_meu_perfil uuid;
  v_id        bigint;
begin
  if v_uid is null and p_dispositivo is null then
    raise exception 'Não foi possível identificar o aparelho.' using errcode = 'P0001';
  end if;
  if char_length(btrim(coalesce(p_mensagem, ''))) not between 1 and 2000 then
    raise exception 'Escreva a mensagem (até 2000 caracteres).' using errcode = 'P0001';
  end if;

  -- No máximo 5 chamados por dia por conta ou aparelho.
  if (select count(*) from public.chamados_suporte
       where criado_em > now() - interval '1 day'
         and ((v_uid is not null and user_id = v_uid) or (p_dispositivo is not null and dispositivo_id = p_dispositivo))) >= 5 then
    raise exception 'Você já abriu muitos chamados hoje. Aguarde a resposta da equipe.' using errcode = 'P0001';
  end if;

  if v_uid is not null then
    select id into v_meu_perfil from public.prestadores where user_id = v_uid;
  end if;

  insert into public.chamados_suporte
    (origem, user_id, prestador_id, dispositivo_id, nome_contato, contato, categoria, assunto)
  values (
    case when v_meu_perfil is not null then 'PRESTADOR' else 'CLIENTE' end,
    v_uid,
    coalesce(v_meu_perfil, (select id from public.prestadores where id = p_prestador_denunciado)),
    p_dispositivo,
    nullif(left(btrim(p_nome), 120), ''),
    nullif(left(btrim(p_contato), 120), ''),
    p_categoria,
    btrim(p_assunto)
  )
  returning id into v_id;

  insert into public.mensagens_suporte (chamado_id, autor, autor_id, texto)
  values (v_id, 'USUARIO', v_uid, btrim(p_mensagem));

  return v_id;
end;
$$;

alter table public.chamados_suporte  enable row level security;
alter table public.mensagens_suporte enable row level security;

create policy chamados_leitura on public.chamados_suporte
  for select to authenticated
  using (user_id = (select auth.uid()) or (select public.is_admin()));
create policy chamados_admin_edicao on public.chamados_suporte
  for update to authenticated
  using ((select public.is_admin())) with check ((select public.is_admin()));

create policy mensagens_leitura on public.mensagens_suporte
  for select to authenticated
  using (exists (select 1 from public.chamados_suporte c
                  where c.id = chamado_id and (c.user_id = (select auth.uid()) or (select public.is_admin()))));
create policy mensagens_envio on public.mensagens_suporte
  for insert to authenticated
  with check (exists (select 1 from public.chamados_suporte c
                       where c.id = chamado_id and (c.user_id = (select auth.uid()) or (select public.is_admin()))));

revoke all on public.chamados_suporte, public.mensagens_suporte from anon, authenticated;
grant select, update on public.chamados_suporte to authenticated;
grant select, insert on public.mensagens_suporte to authenticated;

-- -----------------------------------------------------------------------------
-- 4. FUNÇÕES DO DASHBOARD (somente administradores)
-- As datas são contadas no fuso de Acopiara (America/Fortaleza).
-- -----------------------------------------------------------------------------
create function public.painel_resumo(p_inicio date, p_fim date)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_resultado jsonb;
begin
  if not public.is_admin() then
    raise exception 'Apenas administradores podem ver o painel.' using errcode = '42501';
  end if;
  if p_fim < p_inicio or p_fim - p_inicio > 366 then
    raise exception 'Escolha um período de até 1 ano.' using errcode = 'P0001';
  end if;

  with ev as (
    select e.*, (e.criado_em at time zone 'America/Fortaleza') as local
      from public.eventos_app e
     where (e.criado_em at time zone 'America/Fortaleza')::date between p_inicio and p_fim
  )
  select jsonb_build_object(
    'totais', jsonb_build_object(
      'dispositivos',          (select count(distinct dispositivo_id) from ev),
      'buscas',                (select count(*) from ev where tipo = 'BUSCA'),
      'visualizacoes',         (select count(*) from ev where tipo = 'VISUALIZACAO_PERFIL'),
      'contatos',              (select count(*) from ev where tipo = 'CONTATO_WHATSAPP'),
      'prestadores_aprovados', (select count(*) from public.prestadores where status = 'APROVADO'),
      'prestadores_pendentes', (select count(*) from public.prestadores where status = 'PENDENTE'),
      'novos_prestadores',     (select count(*) from public.prestadores
                                 where (criado_em at time zone 'America/Fortaleza')::date between p_inicio and p_fim),
      'chamados_abertos',      (select count(*) from public.chamados_suporte where status in ('ABERTO', 'EM_ATENDIMENTO'))
    ),
    'por_categoria', coalesce((
      select jsonb_agg(x order by x.contatos desc, x.visualizacoes desc, x.nome)
        from (
          select c.nome, c.slug,
                 count(ev.id) filter (where ev.tipo = 'CONTATO_WHATSAPP')    as contatos,
                 count(ev.id) filter (where ev.tipo = 'VISUALIZACAO_PERFIL') as visualizacoes,
                 count(ev.id) filter (where ev.tipo in ('BUSCA', 'FILTRO_CATEGORIA')) as buscas,
                 (select count(*) from public.prestadores p where p.categoria_id = c.id and p.status = 'APROVADO') as prestadores
            from public.categorias c
            left join ev on ev.categoria_id = c.id
           group by c.id
        ) x), '[]'::jsonb),
    'termos', coalesce((
      select jsonb_agg(x order by x.total desc, x.termo)
        from (
          select termo_busca as termo, count(*) as total
            from ev where tipo = 'BUSCA' and termo_busca is not null
           group by termo_busca
           order by count(*) desc, termo_busca
           limit 15
        ) x), '[]'::jsonb),
    'por_dia', (
      select jsonb_agg(jsonb_build_object(
               'dia', d::date,
               'buscas',        (select count(*) from ev where ev.local::date = d::date and tipo = 'BUSCA'),
               'visualizacoes', (select count(*) from ev where ev.local::date = d::date and tipo = 'VISUALIZACAO_PERFIL'),
               'contatos',      (select count(*) from ev where ev.local::date = d::date and tipo = 'CONTATO_WHATSAPP'),
               'dispositivos',  (select count(distinct dispositivo_id) from ev where ev.local::date = d::date)
             ) order by d)
        from generate_series(p_inicio::timestamp, p_fim::timestamp, interval '1 day') d),
    'por_dia_semana', (
      select jsonb_agg(jsonb_build_object(
               'dia_semana', s,
               'contatos', (select count(*) from ev where extract(dow from ev.local) = s and tipo = 'CONTATO_WHATSAPP'),
               'acessos',  (select count(*) from ev where extract(dow from ev.local) = s)
             ) order by s)
        from generate_series(0, 6) s),
    'por_hora', (
      select jsonb_agg(jsonb_build_object(
               'hora', h,
               'acessos', (select count(*) from ev where extract(hour from ev.local) = h)
             ) order by h)
        from generate_series(0, 23) h),
    'chamados_por_categoria', coalesce((
      select jsonb_agg(x order by x.total desc)
        from (
          select categoria, count(*) as total
            from public.chamados_suporte
           where (criado_em at time zone 'America/Fortaleza')::date between p_inicio and p_fim
           group by categoria
        ) x), '[]'::jsonb)
  ) into v_resultado;

  return v_resultado;
end;
$$;

-- Aparelhos (clientes anônimos) que usaram o app no período.
create function public.painel_dispositivos(p_inicio date, p_fim date, p_limite integer default 200)
returns table (
  dispositivo_id  uuid,
  plataforma      text,
  primeiro_acesso timestamptz,
  ultimo_acesso   timestamptz,
  eventos         bigint,
  buscas          bigint,
  visualizacoes   bigint,
  contatos        bigint
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'Apenas administradores podem ver o painel.' using errcode = '42501';
  end if;

  return query
    select e.dispositivo_id,
           (array_agg(e.plataforma order by e.criado_em desc) filter (where e.plataforma is not null))[1],
           min(e.criado_em),
           max(e.criado_em),
           count(*),
           count(*) filter (where e.tipo = 'BUSCA'),
           count(*) filter (where e.tipo = 'VISUALIZACAO_PERFIL'),
           count(*) filter (where e.tipo = 'CONTATO_WHATSAPP')
      from public.eventos_app e
     where (e.criado_em at time zone 'America/Fortaleza')::date between p_inicio and p_fim
     group by e.dispositivo_id
     order by max(e.criado_em) desc
     limit least(greatest(coalesce(p_limite, 200), 1), 1000);
end;
$$;

-- -----------------------------------------------------------------------------
-- 5. PERMISSÕES DAS FUNÇÕES NOVAS
-- -----------------------------------------------------------------------------
revoke execute on function public.registrar_evento(public.tipo_evento, uuid, text, text, uuid, text) from public;
revoke execute on function public.abrir_chamado(public.categoria_chamado, text, text, text, text, uuid, uuid) from public;
revoke execute on function public.painel_resumo(date, date) from public;
revoke execute on function public.painel_dispositivos(date, date, integer) from public;
revoke execute on function public.chamados_antes_atualizar() from public, anon, authenticated;
revoke execute on function public.mensagens_antes_inserir() from public, anon, authenticated;
revoke execute on function public.mensagens_depois_inserir() from public, anon, authenticated;

grant execute on function public.registrar_evento(public.tipo_evento, uuid, text, text, uuid, text) to anon, authenticated;
grant execute on function public.abrir_chamado(public.categoria_chamado, text, text, text, text, uuid, uuid) to anon, authenticated;
revoke execute on function public.painel_resumo(date, date) from anon;
revoke execute on function public.painel_dispositivos(date, date, integer) from anon;
grant execute on function public.painel_resumo(date, date) to authenticated;
grant execute on function public.painel_dispositivos(date, date, integer) to authenticated;

-- -----------------------------------------------------------------------------
-- 6. SERVIÇOS INICIAIS (sugestões; edite pelo painel)
-- -----------------------------------------------------------------------------
insert into public.servicos (categoria_id, nome, ordem)
select c.id, s.nome, s.ordem
  from (values
    ('eletrica', 'Instalação de tomadas e interruptores', 1),
    ('eletrica', 'Troca de disjuntor e quadro de energia', 2),
    ('eletrica', 'Instalação de chuveiro e ventilador', 3),
    ('construcao', 'Pedreiro', 1),
    ('construcao', 'Pintura', 2),
    ('construcao', 'Instalação de piso e revestimento', 3),
    ('reparos', 'Encanamento e vazamentos', 1),
    ('reparos', 'Montagem de móveis', 2),
    ('reparos', 'Conserto de eletrodomésticos', 3),
    ('limpeza-e-jardim', 'Faxina residencial', 1),
    ('limpeza-e-jardim', 'Jardinagem e poda', 2),
    ('beleza-e-moda', 'Manicure e pedicure', 1),
    ('beleza-e-moda', 'Cabeleireiro', 2),
    ('beleza-e-moda', 'Costura e ajustes', 3),
    ('alimentacao', 'Bolos e confeitaria', 1),
    ('alimentacao', 'Salgados para festas', 2),
    ('digital', 'Design gráfico', 1),
    ('digital', 'Manutenção de celular e computador', 2)
  ) as s (slug, nome, ordem)
  join public.categorias c on c.slug = s.slug
on conflict (categoria_id, nome) do nothing;
