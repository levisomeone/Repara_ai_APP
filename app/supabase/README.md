# Backend do Repara Aí (Supabase)

Este diretório tem o banco de dados do app Flutter. O mesmo banco atende o painel
administrativo web (pasta `Desktop/repara-admin`).

## O que existe

| Parte | Para que serve |
| --- | --- |
| `categorias` | Áreas de serviço que viram filtros no app. |
| `localidades` | Bairros, distritos e sítios de Acopiara. As coordenadas são preenchidas no painel. |
| `termos_lgpd` | Versões do termo de consentimento. A mais recente em vigor é a exigida. |
| `prestadores` | Perfis com status `PENDENTE`, `APROVADO`, `REJEITADO` ou `INATIVO`. |
| `consentimentos_lgpd` | Prova de cada aceite: quem, qual versão, quando. Só o banco escreve. |
| `moderacoes` | Histórico de cada mudança de status. Só administradores leem. |
| `admins` | Quem pode usar o painel administrativo. |
| `buscar_prestadores()` | Catálogo público, ordenado por distância. Não expõe CPF, nome completo nem coordenadas. |
| `obter_prestador()` | Perfil público completo, com WhatsApp. |
| `buscar_prestadores_no_mapa()` | Pontos do mapa, sempre deslocados de 40 a 150 m. |
| `moderar_prestador()` | Aprovar, rejeitar ou desativar, para o painel. |
| bucket `avatares` | Fotos dos perfis. Cada prestador só grava na própria pasta. |
| `servicos` | Serviços aceitos em cada categoria, gerenciados pelo painel. |
| `eventos_app` | Uso anônimo do app (buscas, perfis vistos, cliques no WhatsApp). Alimenta o dashboard. |
| `chamados_suporte` e `mensagens_suporte` | Atendimento: dúvidas, problemas e denúncias enviados pelo app. |
| `documentos_prestador` | Portfólio, certificados e graduação do prestador: até 5 por perfil, cada um com `PENDENTE`, `APROVADO` ou `REJEITADO`. |
| bucket `documentos` | Imagens desses itens (privado, 3 MB). O cliente só abre as aprovadas, por endereço temporário. |
| `documentos_do_prestador()` e `moderar_documento()` | O que o cliente vê no perfil (só aprovados) e a aprovação/recusa feita pelo painel. |
| `registrar_evento()` e `abrir_chamado()` | Portas de entrada do app para eventos e chamados, com limite por aparelho. |
| `painel_resumo()` e `painel_dispositivos()` | Números do dashboard e da tela de clientes. Só administradores. |

Regras que o banco garante, mesmo se alguém mexer no app:

- Todo auto-cadastro entra como `PENDENTE` e exige o aceite da versão vigente do termo.
- Só administrador aprova, rejeita ou marca um perfil como verificado.
- Rejeitar exige um motivo, que o prestador vê no app.
- Se o prestador editar um perfil aprovado, ele volta para análise.
- Cada perfil tem no máximo 5 itens de portfólio, certificado ou graduação. Todo item entra `PENDENTE` e só aparece para o cliente depois que um administrador aprova (e se o perfil também estiver aprovado).
- O prestador pode pausar o perfil (`INATIVO`) e pedir reativação, que volta para `PENDENTE`.

## Como colocar no ar

1. Crie um projeto em https://supabase.com/dashboard. Escolha a região São Paulo.
2. Abra **SQL Editor**, cole o conteúdo de `instalar_tudo.sql` e clique em **Run**.
   Esse arquivo junta todas as migrações e roda uma vez só, num projeto novo.
3. Se criar ou mudar uma migração, rode `npm run db:instalacao` para gerar o arquivo de novo.
   Num banco que já existe, rode só a migração nova, nunca o `instalar_tudo.sql` inteiro.
4. Em **Authentication > Sign In / Providers > Email**, **desligue "Confirm email"**.
   O e-mail do prestador é interno (feito com o CPF/CNPJ) e não recebe mensagens.
5. Em **Project Settings > API Keys**, copie a URL e a chave publicável para:
   - o `config.json` do app (copie de `config.example.json`);
   - o `.env` do painel (copie de `.env.example`).
6. Crie o primeiro administrador (abaixo) e entre no painel.
7. No painel, em **Bairros**, preencha as coordenadas. Só o Centro já vem com uma.
8. No app, crie uma conta de teste, aprove o perfil no painel e veja se ele aparece no catálogo.
   Se o cadastro reclamar de e-mail inválido, troque `LOGIN_DOMAIN` no `config.json` por um
   domínio seu, **antes** de existirem contas de verdade.

### Primeiro administrador

1. Em **Authentication > Users > Add user**, crie o usuário com e-mail e senha e marque **Auto Confirm User**.
2. No SQL Editor, rode trocando o e-mail:

```sql
insert into public.admins (user_id, nome)
select id, 'Nome do administrador' from auth.users where email = 'admin@exemplo.com';
```

### Pela linha de comando (opcional)

Com a Supabase CLI você aplica as migrações sem copiar e colar:

```bash
npx supabase init          # cria supabase/config.toml (mantém a pasta migrations)
npx supabase login
npx supabase link --project-ref SEU_PROJECT_REF
npx supabase db push       # aplica as migrações no projeto
```

## Testar as regras

```bash
npm run test:db
```

Roda todas as migrações num Postgres em memória e confere quem pode ler e
alterar cada coisa. Rode sempre que mudar uma migração.

## Dados de demonstração

`dados_demo.sql` cria prestadores fictícios, 60 dias de uso simulado e alguns
chamados, para ver o painel administrativo preenchido. O fim do arquivo tem o
comando para apagar tudo. Não use em produção.

`profissionais_demo.sql` cria 24 profissionais fictícios (todos aprovados, com
`[DEMO]` no nome completo) e `portfolio_demo.sql` cria 5 itens de portfólio,
certificado e graduação no perfil "AP Design e Social Media". As imagens estão
em `portfolio_demo/`: suba para o bucket `documentos`, dentro da pasta `demo`
(o passo a passo está no fim do `portfolio_demo.sql`).

## Antes de publicar

- Revise o texto do termo LGPD em `dados_iniciais.sql` com quem cuida da parte jurídica.
- Confira a coordenada do Centro e preencha os demais bairros no painel.
- O CPF/CNPJ não é conferido na Receita: a aprovação no painel é o que barra cadastro falso.
- Falta uma forma de recuperar a senha.
- Avise na política de privacidade do app que ele registra estatísticas de uso anônimas.
- Certificados e diplomas podem mostrar CPF, endereço e assinatura. O app avisa o prestador para evitar isso e o painel orienta a recusar imagens assim, mas vale citar também no termo de privacidade.
- A exclusão da conta de login, não só do perfil, precisa de uma Edge Function com a chave secreta. Isso fica para a próxima etapa.
