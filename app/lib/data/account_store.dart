import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import 'backend.dart';
import 'catalog_data.dart';
import 'client_profile.dart';
import 'models.dart';
import 'profile.dart';

export 'backend.dart' show BackendException, traduzirErro;
export 'client_profile.dart';
export 'profile.dart';

class AuthResult {
  const AuthResult.ok() : error = null;
  const AuthResult.fail(this.error);
  final String? error;
  bool get ok => error == null;
}

/// Imagens opcionais do app.
class AppAssets {
  AppAssets._();
  static const String sprite = 'assets/images/profissionais.png';
  static bool spriteAvailable = false;

  static Future<void> init() async {
    try {
      await rootBundle.load(sprite);
      spriteAvailable = true;
    } catch (_) {
      spriteAvailable = false;
    }
  }
}

/// Contas de prestadores, perfis, sessão, favoritos e catálogo.
///
/// Com o Supabase configurado (ver `config.dart`), contas, perfis e catálogo vêm
/// do servidor. Sem configuração, tudo fica no próprio aparelho (demonstração).
/// Os favoritos ficam sempre no aparelho: o cliente não precisa de conta.
class AccountStore {
  AccountStore._();
  static final AccountStore instance = AccountStore._();

  static const String _kAccounts = 'repara-contas';
  static const String _kProfiles = 'repara-perfis';
  static const String _kSession = 'repara-sessao';
  static const String _kSessionExp = 'repara-sessao-expira';
  static const String _kFavorites = 'repara-favorites';
  static const String _kDevice = 'repara-aparelho';
  static const String _kCliente = 'repara-cliente';
  static const Duration _sessionMaxAge = Duration(hours: 8);

  SharedPreferences? _prefs;
  Map<String, dynamic> _accounts = <String, dynamic>{};
  Map<String, dynamic> _profiles = <String, dynamic>{};

  /// Nulo no modo de demonstração.
  Backend? backend;

  /// Cópia do perfil do servidor, para as telas lerem sem esperar.
  ProviderProfile? _perfilRemoto;

  bool get remoto => backend != null;

  /// Dados do cliente (foto, nome, bairro), guardados só neste aparelho.
  final ValueNotifier<ClientProfile> cliente = ValueNotifier<ClientProfile>(const ClientProfile());

  Future<void> salvarCliente(ClientProfile perfil) async {
    cliente.value = perfil;
    if (perfil.vazio) {
      await _prefs?.remove(_kCliente);
    } else {
      await _prefs?.setString(_kCliente, jsonEncode(perfil.toJson()));
    }
  }

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _accounts = _decodeMap(_prefs?.getString(_kAccounts));
    _profiles = _decodeMap(_prefs?.getString(_kProfiles));
    cliente.value = ClientProfile.fromJson(_decodeMap(_prefs?.getString(_kCliente)));
    if (!kBackendConfigurado) return;

    await Supabase.initialize(url: kSupabaseUrl, publishableKey: kSupabaseKey);
    final servidor = backend = Backend(Supabase.instance.client, loginDomain: kLoginDomain);

    // Como no Make, a sessão vale 8 horas.
    if (servidor.userId != null) {
      final expira = _prefs?.getInt(_kSessionExp) ?? 0;
      if (DateTime.now().millisecondsSinceEpoch > expira) {
        try {
          await servidor.sair();
        } catch (_) {}
      }
    }
    // Sem internet o app abre assim mesmo; as telas tentam de novo depois.
    await carregarReferencias();
    await recarregarPerfil();
  }

  /// Traz do servidor as áreas, bairros e serviços cadastrados no painel.
  Future<void> carregarReferencias({bool recarregar = false}) async {
    final servidor = backend;
    if (servidor == null) return;
    try {
      final refs = await servidor.carregarReferencias(recarregar: recarregar).timeout(const Duration(seconds: 8));
      if (refs.categorias.isNotEmpty) {
        kAreas = <AreaInfo>[for (final c in refs.categorias) AreaInfo(c.nome, c.icone)];
      }
      if (refs.localidades.isNotEmpty) {
        kBairros = <String>[for (final l in refs.localidades) l.nome];
        kLocalidadeTipo = <String, String>{for (final l in refs.localidades) l.nome: l.tipo};
        kBairroPontos = <String, Ponto>{
          for (final l in refs.localidades)
            if (l.ponto != null) l.nome: l.ponto!,
        };
      }
      kServicosPorArea = refs.servicosPorArea;
    } catch (error) {
      debugPrint('Listas do servidor indisponíveis: $error');
    }
  }

  Future<void> recarregarPerfil() async {
    final servidor = backend;
    if (servidor == null) return;
    if (servidor.userId == null) {
      _perfilRemoto = null;
      return;
    }
    try {
      _perfilRemoto = await servidor.meuPerfil().timeout(const Duration(seconds: 8));
    } catch (error) {
      debugPrint('Perfil indisponível: $error');
    }
  }

  static Map<String, dynamic> _decodeMap(String? raw) {
    if (raw == null || raw.isEmpty) return <String, dynamic>{};
    try {
      final value = jsonDecode(raw);
      if (value is Map<String, dynamic>) return value;
    } catch (_) {}
    return <String, dynamic>{};
  }

  Future<void> _persist() async {
    await _prefs?.setString(_kAccounts, jsonEncode(_accounts));
    await _prefs?.setString(_kProfiles, jsonEncode(_profiles));
  }

  static String _hash(String salt, String senha) => sha256.convert(utf8.encode('$salt:$senha')).toString();

  static String _newSalt() {
    final random = Random.secure();
    return base64Url.encode(List<int>.generate(16, (_) => random.nextInt(256)));
  }

  /// CPF/CNPJ (só números) de quem está com a sessão aberta, ou null.
  String? get currentDocumento {
    final prefs = _prefs;
    if (prefs == null) return null;
    final expira = prefs.getInt(_kSessionExp) ?? 0;
    if (DateTime.now().millisecondsSinceEpoch > expira) return null;
    if (remoto) return backend!.documento;
    final documento = prefs.getString(_kSession);
    if (documento == null || !_accounts.containsKey(documento)) return null;
    return documento;
  }

  /// Tem sessão aberta (conta criada), com ou sem perfil de prestador.
  bool get isProvider => currentDocumento != null;

  /// Tem perfil de prestador: é quem vê "Sou prestador" e "Meu perfil".
  bool get temPerfilDePrestador {
    final documento = currentDocumento;
    return documento != null && profileFor(documento) != null;
  }

  String? accountName(String documento) {
    if (remoto) return backend!.dadoDaConta('nome');
    final account = _accounts[documento];
    if (account is Map) return account['nome'] as String?;
    return null;
  }

  /// Endereço e área informados ao criar a conta (preenchem o cadastro).
  String accountData(String documento, String chave) {
    if (remoto) return backend!.dadoDaConta(chave);
    final account = _accounts[documento];
    return account is Map ? (account[chave] as String? ?? '') : '';
  }

  Future<void> _startSession(String documento) async {
    final expira = DateTime.now().add(_sessionMaxAge).millisecondsSinceEpoch;
    await _prefs?.setString(_kSession, documento);
    await _prefs?.setInt(_kSessionExp, expira);
  }

  Future<void> logout() async {
    await _prefs?.remove(_kSession);
    await _prefs?.remove(_kSessionExp);
    _perfilRemoto = null;
    try {
      await backend?.sair();
    } catch (_) {}
  }

  Future<AuthResult> login(String documento, String senha) async {
    final servidor = backend;
    if (servidor != null) {
      try {
        await servidor.entrar(documento, senha);
      } catch (error) {
        return AuthResult.fail(traduzirErro(error));
      }
      await _startSession(documento);
      await recarregarPerfil();
      return const AuthResult.ok();
    }
    final account = _accounts[documento];
    if (account is! Map) return const AuthResult.fail('CPF/CNPJ ou senha incorretos.');
    final salt = account['salt'] as String? ?? '';
    if (_hash(salt, senha) != account['senha']) {
      return const AuthResult.fail('CPF/CNPJ ou senha incorretos.');
    }
    await _startSession(documento);
    return const AuthResult.ok();
  }

  /// Cria a conta e já entra nela.
  Future<AuthResult> createAccount({
    required String nome,
    required String documento,
    required String senha,
    required String endereco,
  }) async {
    final servidor = backend;
    if (servidor != null) {
      try {
        await servidor.criarConta(nome: nome, documento: documento, senha: senha, endereco: endereco);
      } catch (error) {
        return AuthResult.fail(traduzirErro(error));
      }
      await _startSession(documento);
      _perfilRemoto = null;
      return const AuthResult.ok();
    }
    if (_accounts.containsKey(documento)) {
      return const AuthResult.fail('Já existe uma conta com este CPF/CNPJ.');
    }
    final salt = _newSalt();
    _accounts[documento] = <String, dynamic>{
      'nome': nome,
      'salt': salt,
      'senha': _hash(salt, senha),
      'endereco': endereco,
      'statusConta': 'ativa',
      'createdAt': DateTime.now().toIso8601String(),
    };
    await _persist();
    await _startSession(documento);
    return const AuthResult.ok();
  }

  ProviderProfile? profileFor(String documento) {
    if (remoto) return _perfilRemoto;
    final data = _profiles[documento];
    if (data is Map<String, dynamic>) return ProviderProfile.fromJson(data);
    return null;
  }

  /// No servidor, lança exceção com mensagem pronta (use `traduzirErro`).
  Future<void> saveProfile(String documento, ProviderProfile profile) async {
    final servidor = backend;
    if (servidor != null) {
      if (_perfilRemoto == null) {
        await servidor.criarPerfil(profile);
      } else {
        await servidor.atualizarPerfil(profile);
      }
      await recarregarPerfil();
      return;
    }
    profile.updatedAt = DateTime.now().toIso8601String();
    _profiles[documento] = profile.toJson();
    await _persist();
  }

  Future<void> pausarPerfil() async {
    await backend?.pausarPerfil();
    await recarregarPerfil();
  }

  Future<void> reativarPerfil() async {
    await backend?.reativarPerfil();
    await recarregarPerfil();
  }

  Future<void> excluirPerfil(String documento) async {
    if (remoto) {
      await backend!.excluirPerfil();
      _perfilRemoto = null;
      return;
    }
    _profiles.remove(documento);
    await _persist();
  }

  List<String> loadFavorites() {
    final raw = _prefs?.getString(_kFavorites);
    if (raw == null) return <String>[];
    try {
      final value = jsonDecode(raw);
      if (value is List) return value.map((v) => '$v').toList();
    } catch (_) {}
    return <String>[];
  }

  Future<void> saveFavorites(List<String> favorites) async {
    await _prefs?.setString(_kFavorites, jsonEncode(favorites));
  }

  /// Código aleatório deste aparelho, para contar o uso sem identificar ninguém.
  String get deviceId {
    final salvo = _prefs?.getString(_kDevice);
    if (salvo != null) return salvo;
    final random = Random.secure();
    final b = List<int>.generate(16, (_) => random.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final hex = b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
    final id = '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-'
        '${hex.substring(16, 20)}-${hex.substring(20)}';
    _prefs?.setString(_kDevice, id);
    return id;
  }

  static String get _plataforma {
    if (kIsWeb) return 'web';
    return defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
  }

  /// Registro anônimo de uso. Nunca atrapalha a tela: erros são ignorados.
  void registrarEvento(String tipo, {String? categoria, String? prestador, String? termo}) {
    final servidor = backend;
    if (servidor == null) return;
    servidor
        .registrarEvento(
          tipo,
          dispositivo: deviceId,
          plataforma: _plataforma,
          categoria: categoria,
          prestador: prestador,
          termo: termo,
        )
        .catchError((Object error) => debugPrint('Evento não registrado: $error'));
  }
}
