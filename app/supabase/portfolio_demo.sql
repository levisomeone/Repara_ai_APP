-- =============================================================================
-- Repara Aí — PORTFÓLIO DE DEMONSTRAÇÃO (perfil "AP Design e Social Media")
--
-- Cria 5 itens no perfil da designer fictícia, para ver na tela como ficam o
-- portfólio, o certificado e a graduação:
--   • 4 já APROVADOS: aparecem para os clientes, com o selo de verificado;
--   • 1 EM ANÁLISE (a graduação): serve para você aprovar no painel admin
--     (menu "Documentos") e ver o item aparecer no app.
--
-- ANTES de rodar, faça duas coisas (passo a passo no fim deste arquivo):
--   1. rodar a migração 20261215120000_documentos.sql;
--   2. rodar profissionais_demo.sql (cria a "AP Design e Social Media");
--   3. subir as 5 imagens da pasta supabase/portfolio_demo para o bucket
--      "documentos", dentro de uma pasta chamada "demo".
--
-- Como usar: Supabase > SQL Editor > New query > cole este arquivo > Run.
-- Pode rodar de novo: os itens antigos desse perfil são apagados antes.
-- =============================================================================

do $$
declare
  v_perfil uuid;
begin
  select id into v_perfil
    from public.prestadores
   where nome_completo like '[DEMO]%' and nome_comercial = 'AP Design e Social Media';

  if v_perfil is null then
    raise exception 'Perfil "AP Design e Social Media" não encontrado. Rode antes o arquivo profissionais_demo.sql.';
  end if;

  delete from public.documentos_prestador where prestador_id = v_perfil;

  insert into public.documentos_prestador (prestador_id, tipo, titulo, descricao, arquivo_path, status)
  values
    (v_perfil, 'PORTFOLIO',   'Identidade visual: Padaria Pão de Casa',
       'Logomarca, paleta de cores, cartão de visita e sacola.',
       'demo/ap-design-1-identidade-padaria.jpg', 'APROVADO'),
    (v_perfil, 'PORTFOLIO',   'Posts para Instagram: Bella Moda',
       'Artes de lançamento, promoção e dicas de look para a loja.',
       'demo/ap-design-2-posts-instagram.jpg', 'APROVADO'),
    (v_perfil, 'PORTFOLIO',   'Cardápio digital: Lanchonete Big Zé',
       'Cardápio com QR Code que leva o pedido direto para o WhatsApp.',
       'demo/ap-design-3-cardapio-digital.jpg', 'APROVADO'),
    (v_perfil, 'CERTIFICADO', 'Design Gráfico e Mídias Sociais',
       'Curso de 80 horas, Instituto Exemplo, março de 2024.',
       'demo/ap-design-4-certificado-design-grafico.jpg', 'APROVADO'),
    (v_perfil, 'GRADUACAO',   'Tecnologia em Design Gráfico',
       'Graduação concluída em dezembro de 2022.',
       'demo/ap-design-5-diploma-design-grafico.jpg', 'PENDENTE');
end;
$$;

-- Conferência: deve mostrar 5 itens (4 APROVADO e 1 PENDENTE).
-- select tipo, titulo, status from public.documentos_prestador order by criado_em;

-- =============================================================================
-- PASSO A PASSO
--
-- 1) Banco: SQL Editor > New query > cole o conteúdo de
--    supabase/migrations/20261215120000_documentos.sql > Run.
--    (Rode uma vez só. Se der "already exists", já estava instalado.)
--
-- 2) Perfis de teste: se ainda não rodou, rode supabase/profissionais_demo.sql.
--
-- 3) Imagens: Storage > Buckets > "documentos" (foi criado pelo passo 1) >
--    Create folder > nome: demo > abra a pasta > Upload files > escolha os 5
--    arquivos .jpg da pasta supabase/portfolio_demo. Os nomes têm de ficar
--    exatamente iguais aos que estão acima neste arquivo.
--
-- 4) Este arquivo: SQL Editor > New query > cole tudo > Run.
--
-- 5) App: abra o app, entre no perfil "AP Design e Social Media" (Digital >
--    Designer gráfica). Em "Qualificações" aparecem 4 itens; toque para ampliar.
--
-- 6) Painel admin: menu "Documentos" > "Em análise" mostra a graduação. Aprove e
--    atualize o perfil no app: o quinto item aparece.
--
-- LIMPEZA — tira só os itens de demonstração (os arquivos você apaga na pasta
-- "demo" do Storage):
--
-- delete from public.documentos_prestador where arquivo_path like 'demo/%';
-- =============================================================================
