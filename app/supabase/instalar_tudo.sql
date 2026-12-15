-- =============================================================================
-- Repara Aí — INSTALAÇÃO COMPLETA DO BANCO (gerado por gerar_instalacao.mjs)
--
-- Cole tudo no SQL Editor de um projeto Supabase NOVO e clique em Run.
-- Roda uma vez só. Está entre BEGIN e COMMIT: se der qualquer erro, nada é
-- criado e você pode rodar de novo depois de corrigir.
--
-- Inclui: 20261208120000_esquema_inicial.sql, 20261208120100_dados_iniciais.sql, 20261209120000_painel_admin.sql, 20261213120000_app_flutter.sql, 20261213150000_correcoes.sql, 20261215120000_documentos.sql
-- =============================================================================

begin;

-- >>>>>>>>>> 20261208120000_esquema_inicial.sql

-- =============================================================================
-- Repara Aí — esquema inicial do banco (Supabase / PostgreSQL)
--
-- Consumido pelo app mobile (chave publicável + login do prestador) e, depois,
-- pelo painel administrativo web (login de administrador).
--
-- Regra geral: o banco é quem garante as regras. O app nunca é confiável para
-- aprovar perfil, marcar "verificado" ou mudar a data do aceite da LGPD.
-- =============================================================================

create extension if not exists unaccent with schema extensions;

-- -----------------------------------------------------------------------------
-- 1. TIPOS
-- -----------------------------------------------------------------------------
create type public.status_moderacao as enum ('PENDENTE', 'APROVADO', 'REJEITADO', 'INATIVO');

-- -----------------------------------------------------------------------------
-- 2. ADMINISTRADORES
-- Quem tem linha nesta tabela é administrador do painel web. O cadastro de
-- administradores é feito pelo painel do Supabase (ver supabase/README.md).
-- -----------------------------------------------------------------------------
create table public.admins (
  user_id   uuid primary key references auth.users (id) on delete cascade,
  nome      text,
  criado_em timestamptz not null default now()
);

create function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.admins where user_id = (select auth.uid()));
$$;

-- Verdadeiro quando quem escreve é um administrador ou o próprio servidor
-- (SQL Editor, migrações, chave secreta). Nesses casos não há JWT de usuário,
-- ou o papel do JWT é service_role.
create function public.contexto_confiavel()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_admin()
      or coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', 'service_role')
         = 'service_role';
$$;

revoke execute on function public.is_admin() from public;
revoke execute on function public.contexto_confiavel() from public;
grant execute on function public.is_admin() to anon, authenticated;
grant execute on function public.contexto_confiavel() to authenticated;

-- -----------------------------------------------------------------------------
-- 3. CATEGORIAS (áreas de serviço exibidas como filtros no app)
-- "icone" é o nome do ícone no design do Figma (zap, brick, wrench...).
-- -----------------------------------------------------------------------------
create table public.categorias (
  id        smallint generated always as identity primary key,
  slug      text     not null unique check (slug ~ '^[a-z0-9-]+$'),
  nome      text     not null unique check (char_length(btrim(nome)) between 2 and 40),
  icone     text     not null default 'wrench',
  ordem     smallint not null default 100,
  ativo     boolean  not null default true,
  criado_em timestamptz not null default now()
);

-- -----------------------------------------------------------------------------
-- 4. LOCALIDADES (bairros, distritos e sítios de Acopiara)
-- A coordenada é aproximada e serve de reserva para o cálculo de distância
-- quando o prestador não informa a própria localização.
-- -----------------------------------------------------------------------------
create table public.localidades (
  id        smallint generated always as identity primary key,
  nome      text not null unique,
  tipo      text not null default 'BAIRRO' check (tipo in ('BAIRRO', 'DISTRITO', 'SITIO')),
  latitude  double precision,
  longitude double precision,
  ativo     boolean not null default true,
  constraint localidades_coord_par_chk check ((latitude is null) = (longitude is null)),
  constraint localidades_coord_chk check (
    latitude is null or (latitude between -90 and 90 and longitude between -180 and 180)
  )
);

-- -----------------------------------------------------------------------------
-- 5. TERMOS DE CONSENTIMENTO (LGPD)
-- Cada versão do termo fica guardada. O cadastro só é aceito com a versão
-- vigente, que é a mais recente com vigente_desde no passado.
-- -----------------------------------------------------------------------------
create table public.termos_lgpd (
  versao        text primary key,
  texto         text not null,
  vigente_desde timestamptz not null default now(),
  criado_em     timestamptz not null default now()
);

create function public.versao_termo_vigente()
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select versao from public.termos_lgpd
  where vigente_desde <= now()
  order by vigente_desde desc
  limit 1;
$$;

-- -----------------------------------------------------------------------------
-- 6. PRESTADORES
-- user_id liga o perfil à conta de login do prestador. Fica nulo quando um
-- administrador faz o onboarding assistido de alguém sem conta.
-- -----------------------------------------------------------------------------
create table public.prestadores (
  id                   uuid primary key default gen_random_uuid(),
  user_id              uuid unique references auth.users (id) on delete cascade,

  -- Identificação (nome_completo e cpf_cnpj nunca saem nas funções públicas)
  nome_completo        text not null check (char_length(btrim(nome_completo)) between 3 and 120),
  nome_comercial       text check (nome_comercial is null or char_length(nome_comercial) <= 80),
  cpf_cnpj             text check (cpf_cnpj is null or cpf_cnpj ~ '^([0-9]{11}|[0-9]{14})$'),
  mei                  boolean not null default false,

  -- Perfil público
  profissao            text not null check (char_length(btrim(profissao)) between 2 and 60),
  destaque             text check (destaque is null or char_length(destaque) <= 120),
  sobre                text check (sobre is null or char_length(sobre) <= 1000),
  categoria_id         smallint not null references public.categorias (id),
  servicos             text[] not null default '{}' check (cardinality(servicos) <= 15),
  qualificacoes        text[] not null default '{}' check (cardinality(qualificacoes) <= 10),
  atende               text[] not null default '{}'
                         check (atende <@ array['Casas', 'Comércios', 'Zona rural']),
  whatsapp             text not null check (whatsapp ~ '^55[1-9][0-9][0-9]{8,9}$'),  -- só dígitos, com 55
  avatar_path          text,  -- caminho no bucket "avatares": <user_id>/<arquivo>

  -- Onde fica e onde atende
  localidade_id        smallint references public.localidades (id),
  bairros_atendidos    text[] not null default '{}' check (cardinality(bairros_atendidos) <= 20),
  latitude             double precision,
  longitude            double precision,

  -- Moderação (só administradores alteram, exceto pausar/reativar)
  status               public.status_moderacao not null default 'PENDENTE',
  motivo_rejeicao      text,
  verificado           boolean not null default false,
  cadastrado_por_admin boolean not null default false,
  moderado_por         uuid references auth.users (id) on delete set null,
  moderado_em          timestamptz,

  -- Consentimento LGPD (obrigatório para existir o cadastro)
  aceite_lgpd_versao   text not null references public.termos_lgpd (versao),
  aceite_lgpd_em       timestamptz not null default now(),

  criado_em            timestamptz not null default now(),
  atualizado_em        timestamptz not null default now(),

  constraint prestadores_coord_par_chk check ((latitude is null) = (longitude is null)),
  constraint prestadores_coord_chk check (
    latitude is null or (latitude between -90 and 90 and longitude between -180 and 180)
  ),
  constraint prestadores_rejeicao_chk check (status <> 'REJEITADO' or motivo_rejeicao is not null)
);

create index prestadores_status_idx    on public.prestadores (status, criado_em);
create index prestadores_categoria_idx on public.prestadores (categoria_id);
create unique index prestadores_cpf_cnpj_unico on public.prestadores (cpf_cnpj) where cpf_cnpj is not null;
-- Evita dois perfis vivos com o mesmo WhatsApp.
create unique index prestadores_whatsapp_unico on public.prestadores (whatsapp)
  where status in ('PENDENTE', 'APROVADO');

-- -----------------------------------------------------------------------------
-- 7. REGISTRO DE CONSENTIMENTOS E HISTÓRICO DE MODERAÇÃO
-- Só triggers escrevem aqui. Nenhum usuário insere ou altera diretamente.
-- -----------------------------------------------------------------------------
create table public.consentimentos_lgpd (
  id             bigint generated always as identity primary key,
  prestador_id   uuid references public.prestadores (id) on delete set null,
  user_id        uuid references auth.users (id) on delete set null,
  termo_versao   text not null references public.termos_lgpd (versao),
  aceito_em      timestamptz not null default now(),
  registrado_por uuid references auth.users (id) on delete set null,  -- admin, no onboarding assistido
  user_agent     text
);
create index consentimentos_prestador_idx on public.consentimentos_lgpd (prestador_id);

create table public.moderacoes (
  id              bigint generated always as identity primary key,
  prestador_id    uuid not null references public.prestadores (id) on delete cascade,
  status_anterior public.status_moderacao,
  status_novo     public.status_moderacao not null,
  motivo          text,
  feito_por       uuid references auth.users (id) on delete set null,
  feito_em        timestamptz not null default now()
);
create index moderacoes_prestador_idx on public.moderacoes (prestador_id, feito_em desc);

-- -----------------------------------------------------------------------------
-- 8. TRIGGERS DE PRESTADORES
-- -----------------------------------------------------------------------------
create function public.prestadores_antes_inserir()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if public.contexto_confiavel() then
    -- Onboarding assistido: o admin pode cadastrar já aprovado.
    new.cadastrado_por_admin := new.user_id is distinct from auth.uid();
    if new.status <> 'PENDENTE' then
      new.moderado_por := auth.uid();
      new.moderado_em  := now();
    end if;
  else
    -- Auto-cadastro pelo app: sempre entra na fila de moderação.
    new.user_id              := auth.uid();
    new.status               := 'PENDENTE';
    new.verificado           := false;
    new.cadastrado_por_admin := false;
    new.motivo_rejeicao      := null;
    new.moderado_por         := null;
    new.moderado_em          := null;

    if new.avatar_path is not null and split_part(new.avatar_path, '/', 1) <> auth.uid()::text then
      raise exception 'A foto precisa estar na sua pasta de arquivos.' using errcode = '42501';
    end if;
  end if;

  if new.aceite_lgpd_versao is distinct from public.versao_termo_vigente() then
    raise exception 'É preciso aceitar a versão atual do termo de consentimento (LGPD).'
      using errcode = 'P0001';
  end if;

  new.aceite_lgpd_em := now();
  new.criado_em      := now();
  new.atualizado_em  := now();
  return new;
end;
$$;

create function public.prestadores_antes_atualizar()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  ignorar constant text[] := array['status', 'atualizado_em', 'aceite_lgpd_versao', 'aceite_lgpd_em',
                                   'motivo_rejeicao', 'moderado_por', 'moderado_em'];
begin
  new.id            := old.id;
  new.criado_em     := old.criado_em;
  new.atualizado_em := now();

  -- Novo aceite do termo: só para a versão vigente, com a hora do servidor.
  if new.aceite_lgpd_versao is distinct from old.aceite_lgpd_versao then
    if new.aceite_lgpd_versao is distinct from public.versao_termo_vigente() then
      raise exception 'É preciso aceitar a versão atual do termo de consentimento (LGPD).'
        using errcode = 'P0001';
    end if;
    new.aceite_lgpd_em := now();
  else
    new.aceite_lgpd_em := old.aceite_lgpd_em;
  end if;

  if public.contexto_confiavel() then
    if new.status is distinct from old.status then
      new.moderado_por := auth.uid();
      new.moderado_em  := now();
      if new.status <> 'REJEITADO' then
        new.motivo_rejeicao := null;
      end if;
    end if;
    return new;
  end if;

  -- Daqui para baixo: o próprio prestador editando pelo app.
  new.user_id              := old.user_id;
  new.verificado           := old.verificado;
  new.cadastrado_por_admin := old.cadastrado_por_admin;
  new.moderado_por         := old.moderado_por;
  new.moderado_em          := old.moderado_em;
  new.motivo_rejeicao      := old.motivo_rejeicao;

  if new.avatar_path is distinct from old.avatar_path
     and new.avatar_path is not null
     and split_part(new.avatar_path, '/', 1) <> auth.uid()::text then
    raise exception 'A foto precisa estar na sua pasta de arquivos.' using errcode = '42501';
  end if;

  -- O prestador só pode pausar o perfil (INATIVO) ou pedir para reativar (PENDENTE).
  if new.status is distinct from old.status
     and not (new.status = 'INATIVO' or (old.status = 'INATIVO' and new.status = 'PENDENTE')) then
    raise exception 'Somente a equipe do Repara Aí pode aprovar ou rejeitar perfis.'
      using errcode = '42501';
  end if;

  -- Qualquer mudança de conteúdo volta o perfil para análise.
  if new.status <> 'INATIVO'
     and (to_jsonb(new) - ignorar) is distinct from (to_jsonb(old) - ignorar) then
    new.status := 'PENDENTE';
  end if;

  if new.status = 'PENDENTE' then
    new.motivo_rejeicao := null;
  end if;

  return new;
end;
$$;

create function public.prestadores_depois_gravar()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  agente text := left(nullif(current_setting('request.headers', true), '')::jsonb ->> 'user-agent', 300);
begin
  if tg_op = 'INSERT' or new.aceite_lgpd_versao is distinct from old.aceite_lgpd_versao then
    insert into public.consentimentos_lgpd (prestador_id, user_id, termo_versao, aceito_em, registrado_por, user_agent)
    values (
      new.id,
      new.user_id,
      new.aceite_lgpd_versao,
      new.aceite_lgpd_em,
      case when new.cadastrado_por_admin then auth.uid() end,
      agente
    );
  end if;

  if tg_op = 'INSERT' or new.status is distinct from old.status then
    insert into public.moderacoes (prestador_id, status_anterior, status_novo, motivo, feito_por)
    values (
      new.id,
      case when tg_op = 'UPDATE' then old.status end,
      new.status,
      case when new.status = 'REJEITADO' then new.motivo_rejeicao end,
      auth.uid()
    );
  end if;

  return null;
end;
$$;

create trigger prestadores_antes_inserir
  before insert on public.prestadores
  for each row execute function public.prestadores_antes_inserir();

create trigger prestadores_antes_atualizar
  before update on public.prestadores
  for each row execute function public.prestadores_antes_atualizar();

create trigger prestadores_depois_gravar
  after insert or update on public.prestadores
  for each row execute function public.prestadores_depois_gravar();

-- -----------------------------------------------------------------------------
-- 9. FUNÇÕES PÚBLICAS DO CATÁLOGO
-- Devolvem só perfis APROVADOS e só campos públicos. A localização exata do
-- prestador nunca sai do banco: o app recebe apenas a distância em km.
-- -----------------------------------------------------------------------------
create function public.distancia_km(
  lat1 double precision, lng1 double precision,
  lat2 double precision, lng2 double precision
)
returns numeric
language sql
immutable
set search_path = ''
as $$
  select case
    when lat1 is null or lng1 is null or lat2 is null or lng2 is null then null
    else round((6371 * 2 * asin(sqrt(
      power(sin(radians(lat2 - lat1) / 2), 2)
      + cos(radians(lat1)) * cos(radians(lat2)) * power(sin(radians(lng2 - lng1) / 2), 2)
    )))::numeric, 1)
  end;
$$;

create function public.texto_busca(valor text)
returns text
language sql
stable
set search_path = ''
as $$
  select lower(extensions.unaccent('extensions.unaccent'::regdictionary, coalesce(valor, '')));
$$;

create function public.buscar_prestadores(
  p_lat       double precision default null,
  p_lng       double precision default null,
  p_categoria text default null,   -- slug da categoria
  p_busca     text default null,
  p_limite    integer default 50,
  p_offset    integer default 0
)
returns table (
  id             uuid,
  nome_exibicao  text,
  profissao      text,
  destaque       text,
  categoria_slug text,
  categoria_nome text,
  bairro         text,
  servicos       text[],
  avatar_path    text,
  verificado     boolean,
  mei            boolean,
  distancia_km   numeric
)
language sql
stable
security definer
set search_path = ''
as $$
  with termo as (
    select '%' || replace(replace(replace(public.texto_busca(btrim(p_busca)), '\', '\\'), '%', '\%'), '_', '\_') || '%' as padrao
    where nullif(btrim(p_busca), '') is not null
  )
  select
    p.id,
    coalesce(nullif(btrim(p.nome_comercial), ''), p.nome_completo),
    p.profissao,
    p.destaque,
    c.slug,
    c.nome,
    l.nome,
    p.servicos,
    p.avatar_path,
    p.verificado,
    p.mei,
    public.distancia_km(p_lat, p_lng, coalesce(p.latitude, l.latitude), coalesce(p.longitude, l.longitude))
  from public.prestadores p
  join public.categorias c on c.id = p.categoria_id and c.ativo
  left join public.localidades l on l.id = p.localidade_id
  where p.status = 'APROVADO'
    and (p_categoria is null or c.slug = p_categoria)
    and (
      not exists (select 1 from termo)
      or public.texto_busca(concat_ws(' ', p.nome_comercial, p.nome_completo, p.profissao, p.destaque,
                                      c.nome, array_to_string(p.servicos, ' ')))
         like (select padrao from termo)
    )
  order by 12 asc nulls last, 10 desc, 2 asc
  limit least(greatest(coalesce(p_limite, 50), 1), 100)
  offset greatest(coalesce(p_offset, 0), 0);
$$;

create function public.obter_prestador(
  p_id  uuid,
  p_lat double precision default null,
  p_lng double precision default null
)
returns table (
  id                uuid,
  nome_exibicao     text,
  profissao         text,
  destaque          text,
  sobre             text,
  categoria_slug    text,
  categoria_nome    text,
  bairro            text,
  bairros_atendidos text[],
  servicos          text[],
  qualificacoes     text[],
  atende            text[],
  whatsapp          text,
  avatar_path       text,
  verificado        boolean,
  mei               boolean,
  distancia_km      numeric
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    p.id,
    coalesce(nullif(btrim(p.nome_comercial), ''), p.nome_completo),
    p.profissao,
    p.destaque,
    p.sobre,
    c.slug,
    c.nome,
    l.nome,
    p.bairros_atendidos,
    p.servicos,
    p.qualificacoes,
    p.atende,
    p.whatsapp,
    p.avatar_path,
    p.verificado,
    p.mei,
    public.distancia_km(p_lat, p_lng, coalesce(p.latitude, l.latitude), coalesce(p.longitude, l.longitude))
  from public.prestadores p
  join public.categorias c on c.id = p.categoria_id and c.ativo
  left join public.localidades l on l.id = p.localidade_id
  where p.id = p_id and p.status = 'APROVADO';
$$;

-- Atalho para o painel administrativo: muda o status e registra o motivo.
create function public.moderar_prestador(
  p_id     uuid,
  p_status public.status_moderacao,
  p_motivo text default null
)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'Apenas administradores podem moderar perfis.' using errcode = '42501';
  end if;

  update public.prestadores
     set status = p_status,
         motivo_rejeicao = case when p_status = 'REJEITADO' then nullif(btrim(p_motivo), '') end
   where id = p_id;

  if not found then
    raise exception 'Perfil não encontrado.' using errcode = 'P0002';
  end if;
end;
$$;

revoke execute on all functions in schema public from public, anon, authenticated;
grant execute on function public.is_admin()                    to anon, authenticated;
grant execute on function public.versao_termo_vigente()        to anon, authenticated;
grant execute on function public.distancia_km(double precision, double precision, double precision, double precision) to anon, authenticated;
grant execute on function public.texto_busca(text)             to anon, authenticated;
grant execute on function public.buscar_prestadores(double precision, double precision, text, text, integer, integer) to anon, authenticated;
grant execute on function public.obter_prestador(uuid, double precision, double precision) to anon, authenticated;
grant execute on function public.moderar_prestador(uuid, public.status_moderacao, text) to authenticated;
grant execute on function public.contexto_confiavel()          to authenticated;

-- -----------------------------------------------------------------------------
-- 10. ROW LEVEL SECURITY
-- -----------------------------------------------------------------------------
alter table public.admins              enable row level security;
alter table public.categorias          enable row level security;
alter table public.localidades         enable row level security;
alter table public.termos_lgpd         enable row level security;
alter table public.prestadores         enable row level security;
alter table public.consentimentos_lgpd enable row level security;
alter table public.moderacoes          enable row level security;

-- admins: só administradores veem a lista; a inclusão é feita pelo painel do Supabase.
create policy admins_leitura on public.admins
  for select to authenticated using ((select public.is_admin()));

-- categorias, localidades e termos: leitura pública; escrita só admin.
create policy categorias_leitura on public.categorias
  for select to anon, authenticated using (ativo or (select public.is_admin()));
create policy categorias_admin on public.categorias
  for all to authenticated using ((select public.is_admin())) with check ((select public.is_admin()));

create policy localidades_leitura on public.localidades
  for select to anon, authenticated using (ativo or (select public.is_admin()));
create policy localidades_admin on public.localidades
  for all to authenticated using ((select public.is_admin())) with check ((select public.is_admin()));

create policy termos_leitura on public.termos_lgpd
  for select to anon, authenticated using (true);
create policy termos_admin on public.termos_lgpd
  for all to authenticated using ((select public.is_admin())) with check ((select public.is_admin()));

-- prestadores: cada prestador vê e edita só o próprio perfil; admin vê e edita todos.
-- Visitantes não leem a tabela: o catálogo usa buscar_prestadores e obter_prestador.
create policy prestadores_dono_leitura on public.prestadores
  for select to authenticated
  using (user_id = (select auth.uid()) or (select public.is_admin()));
create policy prestadores_dono_insercao on public.prestadores
  for insert to authenticated
  with check (user_id = (select auth.uid()) or (select public.is_admin()));
create policy prestadores_dono_edicao on public.prestadores
  for update to authenticated
  using (user_id = (select auth.uid()) or (select public.is_admin()))
  with check (user_id = (select auth.uid()) or (select public.is_admin()));
create policy prestadores_dono_exclusao on public.prestadores
  for delete to authenticated
  using (user_id = (select auth.uid()) or (select public.is_admin()));

-- consentimentos: o prestador vê os próprios aceites; admin vê todos. Ninguém escreve direto.
create policy consentimentos_leitura on public.consentimentos_lgpd
  for select to authenticated
  using (user_id = (select auth.uid()) or (select public.is_admin()));

-- moderações: só admin.
create policy moderacoes_leitura on public.moderacoes
  for select to authenticated using ((select public.is_admin()));

-- -----------------------------------------------------------------------------
-- 11. PERMISSÕES — o GRANT libera a operação, a RLS filtra as linhas
-- -----------------------------------------------------------------------------
revoke all on public.admins, public.prestadores, public.consentimentos_lgpd, public.moderacoes from anon;
revoke all on public.admins, public.consentimentos_lgpd, public.moderacoes from authenticated;
grant select on public.admins, public.consentimentos_lgpd, public.moderacoes to authenticated;

revoke all on public.prestadores from authenticated;
grant select, insert, update, delete on public.prestadores to authenticated;

revoke all on public.categorias, public.localidades, public.termos_lgpd from anon, authenticated;
grant select on public.categorias, public.localidades, public.termos_lgpd to anon, authenticated;
grant insert, update, delete on public.categorias, public.localidades, public.termos_lgpd to authenticated;

-- -----------------------------------------------------------------------------
-- 12. FOTOS DOS PRESTADORES (Supabase Storage)
-- Bucket público para leitura. Cada prestador só grava na pasta <user_id>/.
-- -----------------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('avatares', 'avatares', true, 2097152, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do nothing;

create policy avatares_envio_proprio on storage.objects
  for insert to authenticated
  with check (bucket_id = 'avatares' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy avatares_edicao_propria on storage.objects
  for update to authenticated
  using (bucket_id = 'avatares' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy avatares_exclusao_propria on storage.objects
  for delete to authenticated
  using (bucket_id = 'avatares' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy avatares_admin on storage.objects
  for all to authenticated
  using (bucket_id = 'avatares' and (select public.is_admin()))
  with check (bucket_id = 'avatares' and (select public.is_admin()));

-- >>>>>>>>>> 20261208120100_dados_iniciais.sql

-- =============================================================================
-- Repara Aí — dados iniciais
-- Categorias iguais às áreas do design do Figma, a primeira versão do termo
-- LGPD e o Centro de Acopiara. Pode rodar mais de uma vez sem duplicar.
-- =============================================================================

insert into public.categorias (slug, nome, icone, ordem) values
  ('eletrica',         'Elétrica',         'zap',      1),
  ('construcao',       'Construção',       'brick',    2),
  ('reparos',          'Reparos',          'wrench',   3),
  ('limpeza-e-jardim', 'Limpeza e Jardim', 'brush',    4),
  ('beleza-e-moda',    'Beleza e Moda',    'sparkles', 5),
  ('alimentacao',      'Alimentação',      'cake',     6),
  ('digital',          'Digital',          'palette',  7)
on conflict (slug) do nothing;

-- Coordenada aproximada do centro de Acopiara-CE. Confira no mapa e cadastre os
-- demais bairros, distritos e sítios pelo painel administrativo.
insert into public.localidades (nome, tipo, latitude, longitude) values
  ('Centro', 'BAIRRO', -6.0917, -39.4500)
on conflict (nome) do nothing;

-- RASCUNHO: revise este texto com quem cuida da parte jurídica antes de publicar.
-- Para mudar o termo depois, insira uma nova versão (ex.: '2027-01'); a mais
-- recente vira a vigente e o app passa a pedir o novo aceite.
insert into public.termos_lgpd (versao, texto, vigente_desde) values (
  '2026-12',
  $termo$Termo de consentimento para tratamento de dados pessoais — Repara Aí

Ao se cadastrar como prestador de serviços no Repara Aí, você autoriza o tratamento dos dados abaixo, conforme a Lei nº 13.709/2018 (LGPD).

1. Dados coletados: nome completo, nome comercial, CPF ou CNPJ, número de WhatsApp, foto, profissão, serviços oferecidos, bairros atendidos e localização aproximada do local de atendimento.

2. Finalidade: exibir seu perfil profissional no catálogo público do aplicativo, permitir que moradores de Acopiara entrem em contato com você pelo WhatsApp e calcular a distância aproximada entre você e quem busca o serviço.

3. Dados públicos: nome comercial (ou nome completo, se não houver nome comercial), foto, profissão, serviços, bairro, bairros atendidos e WhatsApp ficam visíveis para qualquer pessoa no aplicativo depois que o perfil for aprovado. O CPF/CNPJ e a sua localização exata não são exibidos.

4. Moderação: a equipe do Repara Aí analisa cada cadastro antes de publicá-lo e pode recusar ou desativar perfis que descumpram as regras da plataforma.

5. Seus direitos: você pode, a qualquer momento, consultar, corrigir, pausar ou excluir seu perfil pelo próprio aplicativo e revogar este consentimento. A exclusão remove seu perfil do catálogo.

6. Registro: guardamos a data, a hora e a versão deste termo que você aceitou, como prova do consentimento.$termo$,
  '2026-12-01T00:00:00-03:00'
)
on conflict (versao) do nothing;

-- >>>>>>>>>> 20261209120000_painel_admin.sql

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

-- >>>>>>>>>> 20261213120000_app_flutter.sql

-- =============================================================================
-- Repara Aí — ajustes para o app Flutter
-- Endereço do prestador (privado), opção de aparecer no mapa com posição
-- aproximada e os bairros usados pelo app.
-- =============================================================================

alter table public.prestadores
  add column endereco text check (endereco is null or char_length(endereco) <= 260),
  add column mostrar_no_mapa boolean not null default false;

-- O app só grava latitude/longitude quando o prestador pede para aparecer no
-- mapa. Mudar posição, endereço ou essa opção não exige nova análise, porque
-- nada disso é texto ou foto publicada.
create or replace function public.prestadores_antes_atualizar()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  ignorar constant text[] := array['status', 'atualizado_em', 'aceite_lgpd_versao', 'aceite_lgpd_em',
                                   'motivo_rejeicao', 'moderado_por', 'moderado_em',
                                   'endereco', 'mostrar_no_mapa', 'latitude', 'longitude'];
begin
  new.id            := old.id;
  new.criado_em     := old.criado_em;
  new.atualizado_em := now();

  -- Novo aceite do termo: só para a versão vigente, com a hora do servidor.
  if new.aceite_lgpd_versao is distinct from old.aceite_lgpd_versao then
    if new.aceite_lgpd_versao is distinct from public.versao_termo_vigente() then
      raise exception 'É preciso aceitar a versão atual do termo de consentimento (LGPD).'
        using errcode = 'P0001';
    end if;
    new.aceite_lgpd_em := now();
  else
    new.aceite_lgpd_em := old.aceite_lgpd_em;
  end if;

  if public.contexto_confiavel() then
    if new.status is distinct from old.status then
      new.moderado_por := auth.uid();
      new.moderado_em  := now();
      if new.status <> 'REJEITADO' then
        new.motivo_rejeicao := null;
      end if;
    end if;
    return new;
  end if;

  -- Daqui para baixo: o próprio prestador editando pelo app.
  new.user_id              := old.user_id;
  new.verificado           := old.verificado;
  new.cadastrado_por_admin := old.cadastrado_por_admin;
  new.moderado_por         := old.moderado_por;
  new.moderado_em          := old.moderado_em;
  new.motivo_rejeicao      := old.motivo_rejeicao;

  if new.avatar_path is distinct from old.avatar_path
     and new.avatar_path is not null
     and split_part(new.avatar_path, '/', 1) <> auth.uid()::text then
    raise exception 'A foto precisa estar na sua pasta de arquivos.' using errcode = '42501';
  end if;

  -- O prestador só pode pausar o perfil (INATIVO) ou pedir para reativar (PENDENTE).
  if new.status is distinct from old.status
     and not (new.status = 'INATIVO' or (old.status = 'INATIVO' and new.status = 'PENDENTE')) then
    raise exception 'Somente a equipe do Repara Aí pode aprovar ou rejeitar perfis.'
      using errcode = '42501';
  end if;

  -- Qualquer mudança de conteúdo volta o perfil para análise.
  if new.status <> 'INATIVO'
     and (to_jsonb(new) - ignorar) is distinct from (to_jsonb(old) - ignorar) then
    new.status := 'PENDENTE';
  end if;

  if new.status = 'PENDENTE' then
    new.motivo_rejeicao := null;
  end if;

  return new;
end;
$$;

-- Pontos do mapa. A posição devolvida é sempre deslocada entre 40 e 150 metros,
-- em uma direção fixa para cada prestador (o ponto não pula a cada consulta).
-- Quem não pediu para aparecer com a própria posição fica no centro do bairro;
-- sem coordenada nenhuma, não aparece no mapa.
create function public.buscar_prestadores_no_mapa()
returns table (id uuid, latitude double precision, longitude double precision)
language sql
stable
security definer
set search_path = ''
as $$
  with base as (
    select p.id,
           case when p.mostrar_no_mapa and p.latitude is not null then p.latitude else l.latitude end as lat,
           case when p.mostrar_no_mapa and p.latitude is not null then p.longitude else l.longitude end as lng,
           abs(pg_catalog.hashtext(p.id::text)::bigint) as h
      from public.prestadores p
      join public.categorias c on c.id = p.categoria_id and c.ativo
      left join public.localidades l on l.id = p.localidade_id
     where p.status = 'APROVADO'
  )
  select b.id,
         b.lat + (sin(radians((b.h % 360)::double precision)) * (40 + b.h % 110)) / 111320,
         b.lng + (cos(radians((b.h % 360)::double precision)) * (40 + b.h % 110)) / (111320 * cos(radians(b.lat)))
    from base b
   where b.lat is not null
   limit 500;
$$;

revoke execute on function public.buscar_prestadores_no_mapa() from public;
grant execute on function public.buscar_prestadores_no_mapa() to anon, authenticated;

-- Bairros oferecidos pelo app. Entram sem coordenada: preencha no painel
-- (Bairros) para que distância e mapa funcionem para quem mora neles.
insert into public.localidades (nome, tipo) values
  ('Vila Aroeira', 'BAIRRO'),
  ('São Sebastião', 'BAIRRO'),
  ('Moreira', 'BAIRRO'),
  ('Cohab', 'BAIRRO'),
  ('Vila Nova', 'BAIRRO'),
  ('Paraíso', 'BAIRRO'),
  ('Alto da Esperança', 'BAIRRO')
on conflict (nome) do nothing;

-- >>>>>>>>>> 20261213150000_correcoes.sql

-- =============================================================================
-- Repara Aí — correções
-- 1. A foto do prestador não era apagada: para remover um arquivo, o Supabase
--    exige permissão de leitura além da de exclusão.
-- 2. O termo da LGPD não citava o endereço, que é coletado. Entra como versão
--    nova: quem já aceitou a anterior continua com o registro dela.
-- =============================================================================

create policy avatares_leitura_propria on storage.objects
  for select to authenticated
  using (bucket_id = 'avatares' and (storage.foldername(name))[1] = (select auth.uid())::text);

insert into public.termos_lgpd (versao, texto, vigente_desde) values (
  '2026-12.1',
  $termo$Termo de consentimento para tratamento de dados pessoais — Repara Aí

Ao se cadastrar como prestador de serviços no Repara Aí, você autoriza o tratamento dos dados abaixo, conforme a Lei nº 13.709/2018 (LGPD).

1. Dados coletados: nome completo, nome comercial, CPF ou CNPJ, número de WhatsApp, foto, profissão, serviços oferecidos, bairros atendidos localização aproximada do local de atendimento e endereço. Se você marcar a opção de aparecer no mapa, também a posição informada por você.

2. Finalidade: exibir seu perfil profissional no catálogo público do aplicativo, permitir que moradores de Acopiara entrem em contato com você pelo WhatsApp e calcular a distância aproximada entre você e quem busca o serviço. O endereço é usado somente pela equipe do Repara Aí, para conferir o cadastro.

3. Dados públicos: nome comercial (ou nome completo, se não houver nome comercial), foto, profissão, serviços, bairro, bairros atendidos e WhatsApp ficam visíveis para qualquer pessoa no aplicativo depois que o perfil for aprovado. O CPF/CNPJ, o endereço e a sua localização exata não são exibidos. No mapa aparece apenas um ponto aproximado.

4. Moderação: a equipe do Repara Aí analisa cada cadastro antes de publicá-lo e pode recusar ou desativar perfis que descumpram as regras da plataforma.

5. Seus direitos: você pode, a qualquer momento, consultar, corrigir, pausar ou excluir seu perfil pelo próprio aplicativo e revogar este consentimento. A exclusão remove seu perfil do catálogo.

6. Registro: guardamos a data, a hora e a versão deste termo que você aceitou, como prova do consentimento.$termo$,
  now()
)
on conflict (versao) do nothing;

-- >>>>>>>>>> 20261215120000_documentos.sql

-- =============================================================================
-- Repara Aí — portfólio, certificados e formação dos prestadores
--
-- Cada perfil pode ter até 5 itens (portfólio, certificado, graduação ou outro).
-- O arquivo (uma imagem) fica no Storage, num bucket PRIVADO; o banco guarda só
-- o caminho e os dados do item, então quase não pesa. Todo item entra "em
-- análise": só aparece para os clientes depois que um administrador aprova.
-- =============================================================================

create type public.tipo_documento   as enum ('PORTFOLIO', 'CERTIFICADO', 'GRADUACAO', 'OUTRO');
create type public.status_documento as enum ('PENDENTE', 'APROVADO', 'REJEITADO');

create table public.documentos_prestador (
  id              uuid primary key default gen_random_uuid(),
  prestador_id    uuid not null references public.prestadores (id) on delete cascade,
  tipo            public.tipo_documento not null,
  titulo          text not null check (char_length(btrim(titulo)) between 2 and 80),
  descricao       text check (descricao is null or char_length(descricao) <= 300),
  arquivo_path    text not null check (char_length(arquivo_path) between 3 and 300),  -- no bucket "documentos": <user_id>/<arquivo>
  status          public.status_documento not null default 'PENDENTE',
  motivo_rejeicao text,
  moderado_por    uuid references auth.users (id) on delete set null,
  moderado_em     timestamptz,
  criado_em       timestamptz not null default now(),
  constraint documentos_rejeicao_chk check (status <> 'REJEITADO' or nullif(btrim(motivo_rejeicao), '') is not null)
);

create index documentos_prestador_idx on public.documentos_prestador (prestador_id, criado_em);
create index documentos_status_idx    on public.documentos_prestador (status, criado_em);
create unique index documentos_arquivo_unico on public.documentos_prestador (arquivo_path);

-- -----------------------------------------------------------------------------
-- Regras: limite de 5 por perfil, entrada sempre em análise, arquivo na própria pasta
-- -----------------------------------------------------------------------------
create function public.documentos_antes_inserir()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- Trava o perfil enquanto conta, para dois envios ao mesmo tempo não passarem do limite.
  perform 1 from public.prestadores where id = new.prestador_id for update;

  if (select count(*) from public.documentos_prestador where prestador_id = new.prestador_id) >= 5 then
    raise exception 'Cada perfil pode ter até 5 itens. Apague um para enviar outro.' using errcode = 'P0001';
  end if;

  if public.contexto_confiavel() then
    if new.status <> 'PENDENTE' then
      new.moderado_por := auth.uid();
      new.moderado_em  := now();
    end if;
  else
    new.status          := 'PENDENTE';
    new.motivo_rejeicao := null;
    new.moderado_por    := null;
    new.moderado_em     := null;
    if split_part(new.arquivo_path, '/', 1) <> auth.uid()::text then
      raise exception 'O arquivo precisa estar na sua pasta de arquivos.' using errcode = '42501';
    end if;
  end if;

  new.criado_em := now();
  return new;
end;
$$;

create function public.documentos_antes_atualizar()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.id           := old.id;
  new.prestador_id := old.prestador_id;
  new.arquivo_path := old.arquivo_path;
  new.criado_em    := old.criado_em;
  if new.status is distinct from old.status then
    new.moderado_por := auth.uid();
    new.moderado_em  := now();
    if new.status <> 'REJEITADO' then new.motivo_rejeicao := null; end if;
  end if;
  return new;
end;
$$;

create trigger documentos_antes_inserir
  before insert on public.documentos_prestador
  for each row execute function public.documentos_antes_inserir();
create trigger documentos_antes_atualizar
  before update on public.documentos_prestador
  for each row execute function public.documentos_antes_atualizar();

-- -----------------------------------------------------------------------------
-- Funções (o catálogo público nunca lê a tabela direto)
-- -----------------------------------------------------------------------------

-- Os itens aprovados de um perfil aprovado: é o que o cliente vê.
create function public.documentos_do_prestador(p_id uuid)
returns table (
  id           uuid,
  tipo         public.tipo_documento,
  titulo       text,
  descricao    text,
  arquivo_path text,
  criado_em    timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  select d.id, d.tipo, d.titulo, d.descricao, d.arquivo_path, d.criado_em
    from public.documentos_prestador d
    join public.prestadores p on p.id = d.prestador_id
   where d.prestador_id = p_id and d.status = 'APROVADO' and p.status = 'APROVADO'
   order by d.criado_em;
$$;

-- Diz se um arquivo do Storage é público (item aprovado de perfil aprovado).
-- Usada pela regra do Storage, que roda como visitante e não pode ler as tabelas.
create function public.documento_publico(p_caminho text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
      from public.documentos_prestador d
      join public.prestadores p on p.id = d.prestador_id
     where d.arquivo_path = p_caminho and d.status = 'APROVADO' and p.status = 'APROVADO'
  );
$$;

-- Quantos arquivos a pessoa já tem na pasta de documentos (a regra de envio do
-- Storage não pode consultar a própria tabela, então passa por esta função).
create function public.arquivos_na_pasta_documentos(p_uid uuid)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select count(*)::int
    from storage.objects o
   where o.bucket_id = 'documentos' and (storage.foldername(o.name))[1] = p_uid::text;
$$;

-- Atalho do painel administrativo: aprova ou recusa (com motivo) um item.
create function public.moderar_documento(
  p_id     uuid,
  p_status public.status_documento,
  p_motivo text default null
)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'Apenas administradores podem moderar documentos.' using errcode = '42501';
  end if;

  update public.documentos_prestador
     set status = p_status,
         motivo_rejeicao = case when p_status = 'REJEITADO' then nullif(btrim(p_motivo), '') end
   where id = p_id;

  if not found then
    raise exception 'Documento não encontrado.' using errcode = 'P0002';
  end if;
end;
$$;

revoke execute on function public.documentos_antes_inserir()   from public, anon, authenticated;
revoke execute on function public.documentos_antes_atualizar() from public, anon, authenticated;
revoke execute on function public.documentos_do_prestador(uuid)                          from public, anon, authenticated;
revoke execute on function public.documento_publico(text)                                from public, anon, authenticated;
revoke execute on function public.moderar_documento(uuid, public.status_documento, text) from public, anon, authenticated;
revoke execute on function public.arquivos_na_pasta_documentos(uuid)                     from public, anon, authenticated;
grant execute on function public.documentos_do_prestador(uuid)                          to anon, authenticated;
grant execute on function public.documento_publico(text)                                to anon, authenticated;
grant execute on function public.moderar_documento(uuid, public.status_documento, text) to authenticated;
grant execute on function public.arquivos_na_pasta_documentos(uuid)                     to authenticated;

-- -----------------------------------------------------------------------------
-- Acesso à tabela: o dono vê, envia e apaga os próprios itens; o admin vê e modera todos
-- -----------------------------------------------------------------------------
alter table public.documentos_prestador enable row level security;

create policy documentos_leitura on public.documentos_prestador
  for select to authenticated
  using (
    (select public.is_admin())
    or exists (select 1 from public.prestadores p where p.id = prestador_id and p.user_id = (select auth.uid()))
  );
create policy documentos_insercao on public.documentos_prestador
  for insert to authenticated
  with check (
    (select public.is_admin())
    or exists (select 1 from public.prestadores p where p.id = prestador_id and p.user_id = (select auth.uid()))
  );
create policy documentos_edicao on public.documentos_prestador
  for update to authenticated
  using ((select public.is_admin())) with check ((select public.is_admin()));
create policy documentos_exclusao on public.documentos_prestador
  for delete to authenticated
  using (
    (select public.is_admin())
    or exists (select 1 from public.prestadores p where p.id = prestador_id and p.user_id = (select auth.uid()))
  );

revoke all on public.documentos_prestador from anon, authenticated;
grant select, insert, update, delete on public.documentos_prestador to authenticated;

-- -----------------------------------------------------------------------------
-- Arquivos (Supabase Storage): bucket PRIVADO, até 3 MB por imagem
-- Cada prestador grava só na pasta <user_id>/ (no máximo 8 arquivos nela, para
-- sobras de envios que falharam não encherem o espaço). O visitante só lê os
-- arquivos de itens já aprovados, por endereço assinado e temporário.
-- -----------------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('documentos', 'documentos', false, 3145728, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do nothing;

create policy documentos_envio_proprio on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'documentos'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and public.arquivos_na_pasta_documentos((select auth.uid())) < 8
  );
create policy documentos_leitura_propria on storage.objects
  for select to authenticated
  using (bucket_id = 'documentos' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy documentos_exclusao_propria on storage.objects
  for delete to authenticated
  using (bucket_id = 'documentos' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy documentos_storage_admin on storage.objects
  for all to authenticated
  using (bucket_id = 'documentos' and (select public.is_admin()))
  with check (bucket_id = 'documentos' and (select public.is_admin()));
create policy documentos_leitura_publica on storage.objects
  for select to anon, authenticated
  using (bucket_id = 'documentos' and (select public.documento_publico(name)));

commit;
