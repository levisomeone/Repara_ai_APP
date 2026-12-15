# Repara aí! — app Flutter (celular)

Versão em Flutter do projeto **Perfil Cidadão Repara aí!** feito no Figma Make.
As telas, cores, textos, ícones e o fluxo são os mesmos do Make, no tamanho de celular.

## Telas

| Make | Flutter |
| --- | --- |
| Abertura (`/`) | `lib/screens/splash_screen.dart` |
| Acesse seu perfil — Entrar / Criar conta (`/prestador/entrar`) | `lib/screens/login_screen.dart` |
| Catálogo (`/catalogo`): Início, Busca, Resultados, Mapa, Favoritos e Perfil do profissional | `lib/screens/catalog/` |
| Painéis: Filtrar, Onde você está?, Mensagem do WhatsApp, Área de atuação | `catalog_sheets.dart`, `location_panel.dart`, `widgets/sheets.dart` |
| Complete seu perfil (`/prestador/perfil`, sem perfil) | `lib/screens/provider/construtor_perfil.dart` |
| Meu perfil (`/prestador/perfil`, com perfil) | `lib/screens/provider/profile_edit_screen.dart` |

## Ver no computador

Dê dois cliques em `testar.bat`. Ele abre o app no Edge, no tamanho de um celular.
Se existir o arquivo `config.json`, o app usa o banco de verdade; sem ele, abre no
**modo demonstração**.

## Ligar o banco de dados (Supabase)

1. Crie o banco seguindo `supabase/README.md`.
2. Copie `config.example.json` para `config.json` e preencha a URL e a chave **publicável**
   do projeto. Nunca coloque a chave secreta (`service_role`) no app.
3. Rode de novo pelo `testar.bat` ou com:

   ```
   flutter run --dart-define-from-file=config.json
   ```

## Rodar no celular Android

Precisa do Android Studio (com JDK 21) e de um emulador, ou de um celular com a
"Depuração USB" ativada. O Android mínimo é o 7.0.

```
flutter create --platforms=android --project-name repara_ai .
flutter run --dart-define-from-file=config.json
```

Para gerar o instalador: `flutter build apk --release --dart-define-from-file=config.json`
(o arquivo sai em `build\app\outputs\flutter-apk\app-release.apk`).
Sem a opção `--dart-define-from-file`, o APK sai em modo demonstração.

## Dados

| | Modo demonstração (sem `config.json`) | Com o Supabase |
| --- | --- | --- |
| Contas e perfis | Ficam só no aparelho | Ficam no banco |
| Catálogo | 6 profissionais de exemplo | Perfis aprovados no painel |
| Favoritos | No aparelho | No aparelho |
| Chamados e denúncias | Não são enviados | Aparecem em Suporte no painel |

- O login continua sendo CPF/CNPJ e senha. Por dentro, o app transforma o número em um
  e-mail interno (`<números>@LOGIN_DOMAIN`), porque o Supabase exige e-mail.
- Por isso **não há "esqueci minha senha"** por enquanto.
- A sessão dura 8 horas.
- Todo perfil novo ou editado vai para análise e só aparece depois de aprovado.
- O acesso ao banco está em `lib/data/backend.dart`.

## Localização e mapa

- O mapa é o **OpenFreeMap** (dados do OpenStreetMap): gratuito e sem chave. Precisa de internet.
- Em "Onde você está?", o app pede a permissão. Se o GPS do Android estiver desligado, o
  próprio sistema pergunta se quer ligar, e há o botão "Ligar localização".
- No navegador não dá para abrir as configurações do aparelho: o app só avisa.
- A localização do cliente não é enviada para ser guardada. O prestador só aparece na própria
  posição se marcar essa opção, e mesmo assim o ponto é deslocado.

## Testes

```
flutter test
cd supabase
npm install
npm run test:db
```

## Fotos dos profissionais de exemplo

O download do Make trouxe a imagem `public/images/profissionais.png` só como um "atalho"
(Git LFS), sem a imagem. Baixe essa imagem pela aba **Files** do Make e salve em
`assets/images/profissionais.png`. Sem ela, os cards mostram as iniciais de cada profissional.

## Fonte

A fonte Inter (a mesma do Make) está em `assets/fonts`, com a licença SIL OFL em `OFL.txt`.

