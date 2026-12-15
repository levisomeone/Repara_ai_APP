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
