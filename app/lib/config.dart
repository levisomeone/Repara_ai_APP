/// Configuração lida na hora de rodar ou compilar:
///
///     flutter run --dart-define-from-file=config.json
///
/// Sem URL e chave, o app abre em modo de demonstração (tudo salvo no aparelho).
library;

const String kSupabaseUrl = String.fromEnvironment('SUPABASE_URL');

/// Chave PUBLICÁVEL. Nunca coloque aqui a chave secreta (secret / service_role).
const String kSupabaseKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

/// O prestador entra com CPF/CNPJ, mas o Supabase exige um e-mail. O app monta
/// `<documento>@<este domínio>`. Nenhum e-mail é enviado para ele, desde que
/// "Confirm email" esteja desligado no projeto.
const String kLoginDomain = String.fromEnvironment('LOGIN_DOMAIN', defaultValue: 'cpf.reparaai.app');

const bool kBackendConfigurado = kSupabaseUrl != '' && kSupabaseKey != '';
