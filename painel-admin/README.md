# Repara Aí · Painel administrativo

Site para os administradores do Repara Aí. Usa o mesmo banco Supabase do app
Flutter. O banco e as migrações ficam na pasta `supabase` do projeto Flutter
(`Downloads/App repara ai flutter/App repara ai flutter/supabase`).

| Tela | O que faz |
| --- | --- |
| Dashboard | Profissionais mais procurados, termos mais buscados, uso por dia, dia da semana e horário, chamados por tipo. |
| Aprovação de perfis | Fila de cadastros pendentes. Aprovar, rejeitar com motivo, desativar e marcar como verificado. Mostra o aceite da LGPD e o histórico. |
| Documentos | Portfólio, certificados e graduação enviados pelos prestadores (até 5 por perfil). Ver a imagem ampliada, aprovar ou recusar com motivo. Só os aprovados aparecem no app. O número de itens esperando análise aparece no menu. |
| Suporte | Chamados abertos pelo app (dúvidas, problemas, denúncias). Responder, mudar situação e prioridade. |
| Serviços | Áreas de atuação que viram filtros no app e os serviços aceitos em cada uma. |
| Bairros | Bairros, distritos e sítios do app, com a coordenada usada no mapa e na distância. |
| Clientes | Aparelhos anônimos que usaram o app e a jornada de cada um (buscas, perfis vistos, contatos). |

Só entra quem estiver na tabela `admins` do banco. Quem garante isso são as
regras do próprio banco, não o site.

## Ver o painel sem banco (modo demonstração)

```bash
npm install
npm run demo            # abre em http://localhost:5173 com dados fictícios
```

Não precisa de login nem de Supabase. As alterações ficam só na memória e somem
ao recarregar. Esse modo nunca entra no site publicado.

## Rodar no computador com o banco de verdade

```bash
npm install
cp .env.example .env    # preencha com a URL e a chave publicável do Supabase
npm run dev             # abre em http://localhost:5173
```

## Publicar para testar online

O site é estático (Vite + React). Antes, aplique as migrações no Supabase e crie
o primeiro administrador (veja o `README.md` da pasta `supabase` do app).

### Vercel

1. Suba esta pasta para um repositório no GitHub.
2. Em vercel.com, clique em **Add New > Project** e importe o repositório.
3. Em **Environment Variables**, adicione `VITE_SUPABASE_URL` e `VITE_SUPABASE_PUBLISHABLE_KEY`.
4. Clique em **Deploy**. O `vercel.json` já configura o build e as rotas.

Sem GitHub: `npx vercel` nesta pasta, e depois `npx vercel --prod`.

### Netlify

1. Suba esta pasta para um repositório no GitHub.
2. Em app.netlify.com, clique em **Add new site > Import an existing project**.
3. Em **Site configuration > Environment variables**, adicione as duas variáveis.
4. Faça o deploy. O `netlify.toml` já configura o build e as rotas.

Sem GitHub: `npm run build` e depois `npx netlify deploy --prod --dir dist`.

Sempre que mudar uma variável de ambiente, gere o site de novo: o Vite grava os
valores no momento do build.

## Ver o painel com dados

O dashboard só mostra números depois que o app é usado. Para testar antes, rode
o arquivo `supabase/dados_demo.sql` do app no SQL Editor do Supabase. O fim do
arquivo tem o comando para apagar esses dados.

## Segurança

- Use só a chave **publicável**. A chave secreta nunca vai para este site.
- O site não aparece em buscadores (`noindex`) e não pode ser embutido em outros sites.
- Para tirar o acesso de alguém, apague a linha da pessoa na tabela `admins`.
