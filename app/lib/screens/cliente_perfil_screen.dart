import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../data/account_store.dart';
import '../data/catalog_data.dart';
import '../data/text_utils.dart';
import '../routes.dart';
import '../theme.dart';
import '../widgets/app_icon.dart';
import '../widgets/common.dart';
import '../widgets/inputs.dart';
import '../widgets/sheets.dart';
import 'provider/onde_atende.dart';
import 'suporte_sheet.dart';
import 'provider/provider_profile_gate.dart';

/// "Configuração de perfil" do cliente: foto, nome e bairro. Fica só neste aparelho.
/// Quem quer divulgar o próprio trabalho usa "Ser prestador", que é outro caminho.
class ClientePerfilScreen extends StatefulWidget {
  const ClientePerfilScreen({super.key});

  @override
  State<ClientePerfilScreen> createState() => _ClientePerfilScreenState();
}

class _ClientePerfilScreenState extends State<ClientePerfilScreen> {
  final AccountStore _store = AccountStore.instance;
  late final ClientProfile _inicial = _store.cliente.value;

  // Quem criou conta já informou o nome lá: serve de ponto de partida.
  late final TextEditingController _nome = TextEditingController(
    text: _inicial.nome.isNotEmpty ? _inicial.nome : (_nomeDaConta ?? ''),
  );
  final FocusNode _nomeFoco = FocusNode();

  late Uint8List? _foto = _inicial.foto;
  Uint8List? _original;
  late String _bairro = _inicial.bairro;
  bool _salvando = false;
  String? _aviso;
  bool _avisoOk = true;
  Timer? _avisoTimer;

  String? get _nomeDaConta {
    final documento = _store.currentDocumento;
    return documento == null ? null : _store.accountName(documento);
  }

  @override
  void dispose() {
    _avisoTimer?.cancel();
    _nome.dispose();
    _nomeFoco.dispose();
    super.dispose();
  }

  bool get _mudou => _nome.text.trim() != _inicial.nome || _bairro != _inicial.bairro || !_mesmaFoto(_foto, _inicial.foto);

  bool _mesmaFoto(Uint8List? a, Uint8List? b) => identical(a, b) || (a == null && b == null);

  void _mostrarAviso(String texto, {bool ok = true}) {
    _avisoTimer?.cancel();
    setState(() {
      _aviso = texto;
      _avisoOk = ok;
    });
    _avisoTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _aviso = null);
    });
  }

  Future<void> _escolherFoto({bool reenquadrar = false}) async {
    FocusScope.of(context).unfocus();
    // 256 px bastam para um avatar pequeno e mantêm o arquivo leve no aparelho.
    final foto = await escolherFotoRecortada(context, original: reenquadrar ? _original : null, tamanho: 256);
    if (!mounted || foto == null) return;
    if (!foto.validType) {
      _mostrarAviso('Use uma imagem JPG, PNG ou WebP.', ok: false);
      return;
    }
    setState(() {
      _foto = foto.bytes;
      _original = foto.original;
    });
  }

  Future<void> _salvar() async {
    FocusScope.of(context).unfocus();
    if (_salvando) return;
    setState(() => _salvando = true);
    try {
      await _store.salvarCliente(ClientProfile(nome: cleanPart(_nome.text), bairro: _bairro, foto: _foto));
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() => _salvando = false);
        _mostrarAviso('Não foi possível salvar neste aparelho. Tente de novo.', ok: false);
      }
    }
  }

  Future<void> _sairDaConta() async {
    final confirmar = await confirmExitDialog(context);
    if (!confirmar || !mounted) return;
    await _store.logout();
    if (mounted) irParaInicio(context);
  }

  Future<void> _serPrestador() async {
    final navigator = Navigator.of(context);
    await navigator.pushNamed(AppRoutes.entrar, arguments: 'criar');
    if (mounted) setState(() {});
  }

  Widget _cartao(String titulo, List<Widget> filhos) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(titulo, style: ts(16, weight: FontWeight.w700, lineHeight: 24)),
          const SizedBox(height: 12),
          ...filhos,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final topo = MediaQuery.of(context).padding.top;
    final tecladoAberto = MediaQuery.of(context).viewInsets.bottom > 0;
    final nome = _nome.text.trim().isEmpty ? 'Você' : _nome.text.trim();
    final logado = _store.isProvider;
    return Scaffold(
      backgroundColor: AppColors.subtle,
      body: Column(
        children: <Widget>[
          Container(
            height: 56 + topo,
            padding: EdgeInsets.only(top: topo, left: 8, right: 8),
            decoration: const BoxDecoration(
              color: AppColors.white,
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: <Widget>[
                RoundIconButton(
                  semanticsLabel: 'Voltar',
                  onTap: () => Navigator.of(context).pop(),
                  icon: const AppIcon('arrow', size: 22, color: AppColors.brand),
                ),
                Expanded(
                  child: Text('Configuração de perfil',
                      textAlign: TextAlign.center, style: ts(16, weight: FontWeight.w600, lineHeight: 24)),
                ),
                const SizedBox(width: 44),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: withGap(<Widget>[
                      if (_aviso != null) MessageBanner(text: _aviso!, ok: _avisoOk),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(16)),
                        child: Column(
                          children: <Widget>[
                            Pressable(
                              onTap: () => _escolherFoto(),
                              semanticsLabel: 'Escolher foto de perfil',
                              child: SizedBox(
                                width: 112,
                                height: 112,
                                child: Stack(
                                  children: <Widget>[
                                    ProviderAvatar(
                                      initials: _nome.text.trim().isEmpty ? '' : initialsOf(nome),
                                      preview: _foto,
                                      background: AppColors.white,
                                    ),
                                    // Sem foto e sem nome, um boneco no lugar das iniciais.
                                    if (_foto == null && _nome.text.trim().isEmpty)
                                      const Positioned.fill(
                                        child: Center(child: AppIcon('user', size: 46, color: AppColors.muted)),
                                      ),
                                    Positioned(
                                      right: 4,
                                      bottom: 4,
                                      child: Container(
                                        width: 32,
                                        height: 32,
                                        decoration: BoxDecoration(
                                          color: AppColors.brand,
                                          shape: BoxShape.circle,
                                          border: Border.all(color: AppColors.white, width: 2),
                                        ),
                                        alignment: Alignment.center,
                                        child: const AppIcon('camera', size: 16, color: AppColors.white),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 8,
                              runSpacing: 8,
                              children: <Widget>[
                                AppButton(
                                  minHeight: 44,
                                  radius: 999,
                                  padding: const EdgeInsets.symmetric(horizontal: 20),
                                  onPressed: () => _escolherFoto(),
                                  children: <Widget>[Text(_foto == null ? 'Escolher foto' : 'Trocar foto')],
                                ),
                                if (_original != null)
                                  AppButton(
                                    kind: ButtonKind.secondary,
                                    minHeight: 44,
                                    radius: 999,
                                    padding: const EdgeInsets.symmetric(horizontal: 20),
                                    onPressed: () => _escolherFoto(reenquadrar: true),
                                    children: const <Widget>[Text('Ajustar o enquadramento')],
                                  ),
                                if (_foto != null)
                                  AppButton(
                                    kind: ButtonKind.secondary,
                                    minHeight: 44,
                                    radius: 999,
                                    padding: const EdgeInsets.symmetric(horizontal: 20),
                                    onPressed: () => setState(() {
                                      _foto = null;
                                      _original = null;
                                    }),
                                    children: const <Widget>[Text('Remover foto')],
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Você escolhe a parte da foto que fica no círculo.',
                              textAlign: TextAlign.center,
                              style: ts(12, color: AppColors.secondary, lineHeight: 17),
                            ),
                          ],
                        ),
                      ),
                      _cartao('Seus dados', <Widget>[
                        const FieldLabel('Nome', suffix: '(opcional)'),
                        const SizedBox(height: 6),
                        ControlField(
                          controller: _nome,
                          focusNode: _nomeFoco,
                          hint: 'Como você quer ser chamado',
                          maxLength: 60,
                          keyboardType: TextInputType.name,
                          textCapitalization: TextCapitalization.words,
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: 16),
                        const FieldLabel('Seu bairro', suffix: '(opcional)'),
                        const SizedBox(height: 4),
                        Text('Quem atende no seu bairro aparece primeiro na busca.',
                            style: ts(12, color: AppColors.muted, lineHeight: 16)),
                        const SizedBox(height: 10),
                        SeletorLocalidades(
                          opcoes: kBairros,
                          selecionadas: <String>{_bairro},
                          onTap: (b) => setState(() => _bairro = _bairro == b ? '' : b),
                        ),
                      ]),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: AppColors.okBg, borderRadius: BorderRadius.circular(12)),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Padding(
                              padding: EdgeInsets.only(top: 2),
                              child: AppIcon('lock', size: 16, color: AppColors.teal),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Estes dados ficam só neste aparelho. Eles não vão para o servidor e os '
                                'prestadores não veem.',
                                style: ts(13, color: AppColors.teal, lineHeight: 19),
                              ),
                            ),
                          ],
                        ),
                      ),
                      _cartao('Quer divulgar o seu trabalho?', <Widget>[
                        Text(
                          'Quem oferece serviços monta um perfil de prestador, com foto, certificados e os lugares '
                          'que atende. É um cadastro à parte, que passa pela análise da equipe.',
                          style: ts(13, color: AppColors.secondary, lineHeight: 19),
                        ),
                        const SizedBox(height: 12),
                        AppButton(
                          kind: ButtonKind.outline,
                          minHeight: 48,
                          onPressed: _serPrestador,
                          children: const <Widget>[Text('Ser prestador')],
                        ),
                      ]),
                      if (_store.remoto)
                        _cartao('Ajuda e suporte', <Widget>[
                          Text('Dúvida, problema no app, sugestão ou denúncia? A equipe do Repara aí! recebe e responde.',
                              style: ts(13, color: AppColors.secondary, lineHeight: 19)),
                          const SizedBox(height: 12),
                          AppButton(
                            kind: ButtonKind.outline,
                            minHeight: 48,
                            onPressed: () => abrirSuporte(context),
                            children: const <Widget>[Text('Falar com a equipe')],
                          ),
                        ]),
                      if (logado)
                        Align(
                          alignment: Alignment.center,
                          child: TextLink(
                            fontSize: 14,
                            minHeight: 44,
                            onTap: _sairDaConta,
                            children: const <Widget>[
                              AppIcon('logout', size: 18, color: AppColors.brand),
                              Text('Sair da conta'),
                            ],
                          ),
                        ),
                    ], 16, axis: Axis.vertical),
                  ),
                ),
              ),
            ),
          ),
          if (!tecladoAberto)
            SaveBar(
              label: _salvando ? 'Salvando…' : 'Salvar',
              onPressed: _salvando || !_mudou ? null : _salvar,
            ),
        ],
      ),
    );
  }
}
