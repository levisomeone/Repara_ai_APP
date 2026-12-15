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
