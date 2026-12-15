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
