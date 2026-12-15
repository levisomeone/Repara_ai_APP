# Repara aí!

Aplicativo que busca diminuir barreiras de visibilidade e facilitar problemas do dia a dia, conectando moradores de Acopiara-CE a prestadores de serviços locais.

Projeto Integrador · IFCE Campus Acopiara.

## O que tem aqui

| Pasta | O que é |
| --- | --- |
| [`app/`](app/) | App para celular, feito em Flutter. Busca por serviço e bairro, mapa com raio de busca, perfil do prestador com portfólio e certificados, cadastro de prestador e suporte. Inclui o banco de dados (Supabase) em `app/supabase/`. |
| [`painel-admin/`](painel-admin/) | Painel de administração web (React + Vite). Aprovação de cadastros e documentos, suporte, bairros, serviços e indicadores de uso. |

Os dois usam o mesmo projeto no Supabase. Só a chave **publicável** é usada; nunca coloque a chave secreta (`service_role`) no app nem no painel.

## Como rodar

**App** (precisa do Flutter):

```
cd app
flutter pub get
flutter run --dart-define-from-file=config.json
```

Sem o `config.json`, o app abre em modo de demonstração. Copie `config.example.json` para `config.json` e preencha a URL e a chave publicável do seu projeto Supabase para usar o banco de verdade. Veja `app/supabase/README.md` para criar o banco.

**Painel** (precisa do Node.js):

```
cd painel-admin
npm install
npm run dev      # com o banco de verdade (copie .env.example para .env)
npm run demo     # modo demonstração, sem banco
```

## Sugestões e melhorias

Abra uma *issue* ou envie um *pull request*. Toda ajuda é bem-vinda.

## Equipe

Leandro Vital Pinho, João Victor de Sousa Pinho, Douglas Souza Andrade e Pedro Levi Pereira da Silva.
