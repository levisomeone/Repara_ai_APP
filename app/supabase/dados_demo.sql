-- =============================================================================
-- Repara Aí — DADOS DE DEMONSTRAÇÃO (opcional, só para testar o painel)
--
-- Cria 8 prestadores fictícios (nomes começam com "[DEMO]"), 60 dias de uso
-- simulado do app e alguns chamados de suporte. Rode no SQL Editor DEPOIS das
-- migrações. Para apagar tudo, rode o bloco "LIMPEZA" no fim do arquivo.
-- NÃO rode em produção com usuários reais.
-- =============================================================================

insert into public.prestadores
  (nome_completo, nome_comercial, profissao, destaque, categoria_id, servicos, whatsapp,
   localidade_id, latitude, longitude, mostrar_no_mapa, status, verificado, aceite_lgpd_versao, atende)
select '[DEMO] ' || d.nome, d.comercial, d.profissao, d.destaque, c.id, d.servicos, d.whatsapp,
       (select id from public.localidades where nome = 'Centro'),
       -6.0917 + d.dlat, -39.4500 + d.dlng, true, d.status::public.status_moderacao, d.verificado,
       public.versao_termo_vigente(), array['Casas']
  from (values
    ('José Ferreira',   'Zé Elétrica',      'Eletricista',  'Atendo emergências 24h', 'eletrica',         array['Instalação de tomadas','Troca de disjuntor'], '5588990000001',  0.004,  0.002, 'APROVADO', true),
    ('Maria Souza',     'Maria Unhas',      'Manicure',     'Atendo em domicílio',    'beleza-e-moda',    array['Manicure e pedicure'],                        '5588990000002', -0.006,  0.005, 'APROVADO', true),
    ('Antônio Lima',    'Toinho Encanador', 'Encanador',    'Vazamento? Me chama.',   'reparos',          array['Encanamento e vazamentos'],                   '5588990000003',  0.010, -0.008, 'APROVADO', false),
    ('Francisca Alves', 'Doces da Chica',   'Confeiteira',  'Bolos sob encomenda',    'alimentacao',      array['Bolos e confeitaria'],                        '5588990000004', -0.002, -0.003, 'APROVADO', false),
    ('Raimundo Costa',  null,               'Pedreiro',     null,                     'construcao',       array['Pedreiro','Pintura'],                         '5588990000005',  0.020,  0.015, 'APROVADO', false),
    ('Ana Paula Rocha', 'AP Design',        'Designer',     'Logos e artes para redes','digital',         array['Design gráfico'],                             '5588990000006',  0.001,  0.001, 'APROVADO', false),
    ('Carlos Mendes',   'Carlinhos Jardins','Jardineiro',   null,                     'limpeza-e-jardim', array['Jardinagem e poda'],                          '5588990000007', -0.015,  0.010, 'PENDENTE', false),
    ('Luiza Martins',   'Lu Costura',       'Costureira',   'Ajustes no mesmo dia',   'beleza-e-moda',    array['Costura e ajustes'],                          '5588990000008',  0.003, -0.012, 'PENDENTE', false)
  ) as d (nome, comercial, profissao, destaque, slug, servicos, whatsapp, dlat, dlng, status, verificado)
  join public.categorias c on c.slug = d.slug;

-- 60 dias de uso: mais acessos de dia e em dias úteis, eletricista e encanador mais procurados.
with aparelhos as (
  select gen_random_uuid() as id,
         (array['android','android','android','ios','web'])[1 + floor(random() * 5)::int] as plataforma
    from generate_series(1, 180)
),
sessoes as (
  select a.id, a.plataforma,
         date_trunc('day', now()) - (floor(random() * 60) || ' days')::interval
           + ((7 + floor(random() * 15)) || ' hours')::interval
           + (floor(random() * 60) || ' minutes')::interval as quando
    -- 1 a 4 sessões por aparelho (o hash garante quantidades diferentes por aparelho)
    from aparelhos a
    cross join lateral generate_series(1, 1 + abs(hashtext(a.id::text)) % 4)
),
escolhas as (
  select s.*,
         random() as sorte, -- sorteio por sessão: decide se a pessoa chamou no WhatsApp
         (array['Zé Elétrica','Zé Elétrica','Toinho Encanador','Toinho Encanador','Maria Unhas',
                'Doces da Chica','AP Design','[DEMO] Raimundo Costa'])[1 + floor(random() * 8)::int] as alvo,
         (array['tomada queimada','vazamento na pia','chuveiro não esquenta','unha em gel','bolo de aniversário',
                'pedreiro','disjuntor desarmando','cano estourado','logo para loja','reforma banheiro'])[1 + floor(random() * 10)::int] as termo
    from sessoes s
    where extract(dow from s.quando) between 1 and 6 or random() < 0.5
)
insert into public.eventos_app (tipo, dispositivo_id, plataforma, categoria_id, prestador_id, termo_busca, criado_em)
select ev.tipo::public.tipo_evento, e.id, e.plataforma, p.categoria_id,
       case when ev.tipo in ('VISUALIZACAO_PERFIL', 'CONTATO_WHATSAPP') then p.id end,
       case when ev.tipo = 'BUSCA' then e.termo end,
       e.quando + (ev.ordem || ' minutes')::interval
  from escolhas e
  join public.prestadores p on coalesce(p.nome_comercial, p.nome_completo) = e.alvo
  cross join lateral (values ('ABERTURA_APP', 0), ('BUSCA', 1), ('VISUALIZACAO_PERFIL', 2),
                             ('CONTATO_WHATSAPP', 3)) as ev (tipo, ordem)
 where ev.tipo <> 'CONTATO_WHATSAPP' or e.sorte < 0.45;

insert into public.chamados_suporte (origem, dispositivo_id, nome_contato, contato, categoria, assunto, status, prioridade, criado_em)
values
  ('CLIENTE', gen_random_uuid(), 'Pedro', '88 99999-1111', 'DENUNCIA', '[DEMO] Prestador não apareceu', 'ABERTO', 'ALTA', now() - interval '2 days'),
  ('CLIENTE', gen_random_uuid(), null, null, 'SUGESTAO', '[DEMO] Colocar categoria de mecânico', 'ABERTO', 'NORMAL', now() - interval '5 days'),
  ('CLIENTE', gen_random_uuid(), 'Rita', 'rita@exemplo.com', 'DUVIDA', '[DEMO] Como favoritar um profissional?', 'ABERTO', 'BAIXA', now() - interval '12 days');

insert into public.mensagens_suporte (chamado_id, autor, texto)
select id, 'USUARIO', 'Mensagem de demonstração para o chamado: ' || assunto
  from public.chamados_suporte where assunto like '[DEMO]%';

-- Resolve depois das mensagens: uma mensagem do usuário reabre o chamado.
update public.chamados_suporte set status = 'RESOLVIDO' where assunto = '[DEMO] Como favoritar um profissional?';

-- =============================================================================
-- LIMPEZA — apaga tudo que este arquivo criou:
--
-- delete from public.chamados_suporte where assunto like '[DEMO]%';
-- delete from public.eventos_app where prestador_id in (select id from public.prestadores where nome_completo like '[DEMO]%')
--    or dispositivo_id in (select dispositivo_id from public.eventos_app e join public.prestadores p on p.id = e.prestador_id where p.nome_completo like '[DEMO]%');
-- delete from public.prestadores where nome_completo like '[DEMO]%';
-- =============================================================================
