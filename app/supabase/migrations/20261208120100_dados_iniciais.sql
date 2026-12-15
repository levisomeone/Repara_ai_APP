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
