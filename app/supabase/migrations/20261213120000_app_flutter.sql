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
