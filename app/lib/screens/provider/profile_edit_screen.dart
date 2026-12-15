import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/account_store.dart';
import '../../data/catalog_data.dart';
import '../../data/text_utils.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/inputs.dart';
import '../../widgets/sheets.dart';
import '../suporte_sheet.dart';
import 'documentos_section.dart';
import 'onde_atende.dart';
import 'provider_profile_gate.dart';
import 'public_fields.dart';

const int _maxAbout = 800;
const int _minAbout = 80;
const int _maxPhoto = 5 * 1024 * 1024;

/// "Meu perfil" (provider-profile.tsx): editar foto, dados, endereço e trabalho.
class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({super.key, required this.documento, required this.profile, required this.onRemoved});
  final String documento;
  final ProviderProfile profile;
  final VoidCallback onRemoved;

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  late ProviderProfile _profile = widget.profile;
  late final AddressParts _address = parseAddress(widget.profile.endereco);

  late final TextEditingController _nome = TextEditingController(text: widget.profile.nomeCompleto);
  late final TextEditingController _documento = TextEditingController(text: formatCpfCnpj(widget.documento));
  late final TextEditingController _rua = TextEditingController(text: _address.rua);
  late final CamposPublicosController _publicos = CamposPublicosController(widget.profile);
  late final TextEditingController _cidade = TextEditingController(text: _address.cidade);
  late final TextEditingController _uf = TextEditingController(text: _address.uf);
  late final TextEditingController _complemento = TextEditingController(text: _address.complemento);
  late final TextEditingController _sobre = TextEditingController(text: widget.profile.sobre);
  late String _area = widget.profile.area;

  final Map<String, FocusNode> _focus = <String, FocusNode>{
    for (final key in const <String>['nomeCompleto', 'documento', 'rua', 'cidade', 'uf', 'complemento', 'sobre'])
      key: FocusNode(),
  };

  PickedPhoto? _photo;
  final Map<String, bool> _touched = <String, bool>{};
  Map<String, String> _serverErrors = <String, String>{};
  String? _message;
  bool _messageOk = false;
  Timer? _messageTimer;
  bool _pending = false;

  @override
  void initState() {
    super.initState();
    _focus.forEach((key, node) {
      node.addListener(() {
        if (!mounted) return;
        setState(() {
          if (!node.hasFocus && (key == 'nomeCompleto' || key == 'uf' || key == 'sobre')) _touched[key] = true;
        });
      });
    });
  }

  @override
  void dispose() {
    _messageTimer?.cancel();
    _publicos.dispose();
    for (final c in <TextEditingController>[_nome, _documento, _rua, _cidade, _uf, _complemento, _sobre]) {
      c.dispose();
    }
    for (final node in _focus.values) {
      node.dispose();
    }
    super.dispose();
  }

  Map<String, String> get _errors {
    final found = <String, String>{};
    if (_nome.text.trim().length < 3) found['nomeCompleto'] = 'Informe seu nome completo.';
    if (!isValidCpfCnpj(widget.documento)) found['documento'] = 'CPF ou CNPJ inválido.';
    final uf = _uf.text.trim();
    if (uf.isNotEmpty && !RegExp(r'^[A-Za-z]{2}$').hasMatch(uf)) found['uf'] = 'Use a sigla com 2 letras.';
    if (!kAreaNames.contains(_area)) found['area'] = 'Selecione uma área de atuação.';
    final about = _sobre.text.trim().length;
    if (about < _minAbout) {
      found['sobre'] = 'Descreva seu trabalho com pelo menos $_minAbout caracteres.';
    } else if (about > _maxAbout) {
      found['sobre'] = 'Use no máximo $_maxAbout caracteres.';
    }
    final photo = _photo;
    if (photo != null && (!photo.validType || photo.size > _maxPhoto)) {
      found['foto'] = 'Envie uma imagem JPG, PNG ou WebP de até 5 MB.';
    }
    found.addAll(_publicos.erros(_area));
    return found;
  }

  String? _shown(String name) {
    final server = _serverErrors[name];
    if (server != null && server.isNotEmpty) return server;
    final show = (_touched[name] ?? false) || (name == 'foto' && _photo != null);
    return show ? _errors[name] : null;
  }

  void _changed(String name) => setState(() => _serverErrors = <String, String>{..._serverErrors, name: ''});

  void _showMessage(String text, bool ok) {
    _messageTimer?.cancel();
    setState(() {
      _message = text;
      _messageOk = ok;
    });
    if (ok) {
      _messageTimer = Timer(const Duration(seconds: 4), () {
        if (mounted) setState(() => _message = null);
      });
    }
  }

  Future<void> _choosePhoto({bool reenquadrar = false}) async {
    FocusScope.of(context).unfocus();
    final photo = await escolherFotoRecortada(context, original: reenquadrar ? _photo?.original : null);
    if (!mounted || photo == null) return;
    setState(() => _photo = photo);
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _touched.addAll(<String, bool>{'nomeCompleto': true, 'uf': true, 'area': true, 'sobre': true, 'publicos': true});
    });
    if (_errors.isNotEmpty || _pending) return;

    final nomeCompleto = cleanPart(_nome.text);
    final sobre = _sobre.text.trim();
    final rua = cleanPart(_rua.text);
    final complemento = cleanPart(_complemento.text);
    final cidade = cleanPart(_cidade.text);
    final uf = cleanPart(_uf.text).toUpperCase();
    final fieldErrors = <String, String>{};
    if (nomeCompleto.length < 3) fieldErrors['nomeCompleto'] = 'Informe seu nome completo.';
    if (nomeCompleto.length > 120) fieldErrors['nomeCompleto'] = 'Use até 120 caracteres.';
    if (!kAreaNames.contains(_area)) fieldErrors['area'] = 'Selecione sua área de atuação.';
    if (sobre.length < 80) fieldErrors['sobre'] = 'Descreva seu trabalho com pelo menos 80 caracteres.';
    if (sobre.length > _maxAbout) fieldErrors['sobre'] = 'Use no máximo $_maxAbout caracteres.';
    if (uf.isNotEmpty && !RegExp(r'^[A-Z]{2}$').hasMatch(uf)) fieldErrors['uf'] = 'Use a sigla com 2 letras.';
    if (rua.length > 120) fieldErrors['rua'] = 'Use até 120 caracteres.';
    if (cidade.length > 60) fieldErrors['cidade'] = 'Use até 60 caracteres.';
    if (complemento.length > 60) fieldErrors['complemento'] = 'Use até 60 caracteres.';
    if (fieldErrors.isNotEmpty) {
      setState(() => _serverErrors = fieldErrors);
      _showMessage('Revise os campos destacados.', false);
      return;
    }

    setState(() => _pending = true);
    try {
      String? avatarPath = _profile.avatarPath;
      final photo = _photo;
      if (photo != null) avatarPath = await savePhoto(photo);
      final atualizado = ProviderProfile(
        nomeCompleto: nomeCompleto,
        area: _area,
        sobre: sobre,
        endereco: formatAddress(AddressParts(rua: rua, complemento: complemento, cidade: cidade, uf: uf)),
        avatarPath: avatarPath,
        consentimentoLgpd: _profile.consentimentoLgpd,
        situacao: _profile.situacao,
        createdAt: _profile.createdAt,
        updatedAt: _profile.updatedAt,
      );
      _publicos.aplicar(atualizado);
      await AccountStore.instance.saveProfile(widget.documento, atualizado);
      if (!mounted) return;
      setState(() {
        _profile = AccountStore.instance.profileFor(widget.documento) ?? atualizado;
        _photo = null;
        _serverErrors = <String, String>{};
        _pending = false;
      });
      _showMessage('Perfil atualizado!', true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _pending = false);
      _showMessage(traduzirErro(error), false);
    }
  }

  Future<void> _executar(Future<void> Function() acao, String sucesso) async {
    setState(() => _pending = true);
    try {
      await acao();
      if (!mounted) return;
      setState(() {
        _pending = false;
        _profile = AccountStore.instance.profileFor(widget.documento) ?? _profile;
      });
      _showMessage(sucesso, true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _pending = false);
      _showMessage(traduzirErro(error), false);
    }
  }

  Future<void> _excluir() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.white,
        title: Text('Excluir seu perfil?', style: ts(16, weight: FontWeight.w700)),
        content: Text('Ele sai do catálogo e os dados do perfil são apagados.', style: ts(13, lineHeight: 20)),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Excluir')),
        ],
      ),
    );
    if (!(confirmar ?? false) || !mounted) return;
    try {
      await AccountStore.instance.excluirPerfil(widget.documento);
      widget.onRemoved();
    } catch (error) {
      _showMessage(traduzirErro(error), false);
    }
  }

  /// Situação do perfil no servidor.
  Widget _situacao() {
    final (String titulo, String texto, bool ok) = switch (_profile.situacao) {
      'APROVADO' => ('Publicado', 'Seu perfil aparece no catálogo.', true),
      'REJEITADO' => (
          'Não aprovado',
          '${_profile.motivoRejeicao ?? ''}\nAjuste os dados e salve para enviar de novo.',
          false,
        ),
      'INATIVO' => ('Pausado', 'Seu perfil está fora do catálogo.', false),
      _ => ('Em análise', 'Seu perfil aparece no app depois da aprovação.', true),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        MessageBanner(text: '$titulo. $texto', ok: ok),
        const SizedBox(height: 8),
        if (_profile.situacao == 'INATIVO')
          AppButton(
            minHeight: 48,
            onPressed: _pending ? null : () => _executar(AccountStore.instance.reativarPerfil, 'Pedido de reativação enviado.'),
            children: const <Widget>[Text('Reativar perfil')],
          )
        else
          AppButton(
            kind: ButtonKind.outline,
            minHeight: 48,
            onPressed: _pending ? null : () => _executar(AccountStore.instance.pausarPerfil, 'Perfil pausado.'),
            children: const <Widget>[Text('Pausar meu perfil')],
          ),
      ],
    );
  }

  Widget _card(String title, List<Widget> children) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: const <BoxShadow>[BoxShadow(color: Color(0x080F1F2A), offset: Offset(0, 1), blurRadius: 2)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(title, style: ts(16, weight: FontWeight.w600, lineHeight: 24)),
          const SizedBox(height: 12),
          ...withGap(children, 16, axis: Axis.vertical),
        ],
      ),
    );
  }

  Widget _labeled(String label, Widget control, {String? error, String? suffix, Widget? help}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        FieldLabel(label, suffix: suffix),
        const SizedBox(height: 6),
        control,
        if (help != null) ...<Widget>[const SizedBox(height: 6), help],
        FieldErrorText(error),
      ],
    );
  }

  ControlField _control(
    String key,
    TextEditingController controller, {
    int? maxLength,
    TextInputType? keyboardType,
    List<TextInputFormatter>? formatters,
    TextCapitalization capitalization = TextCapitalization.none,
    int lines = 1,
    bool readOnly = false,
  }) {
    return ControlField(
      controller: controller,
      focusNode: _focus[key]!,
      maxLength: maxLength,
      keyboardType: keyboardType,
      inputFormatters: formatters,
      textCapitalization: capitalization,
      minLines: lines,
      maxLines: lines,
      readOnly: readOnly,
      invalid: _shown(key) != null,
      onChanged: (_) => _changed(key),
    );
  }

  @override
  Widget build(BuildContext context) {
    final invalid = _errors.isNotEmpty;
    final nome = _nome.text.isNotEmpty ? _nome.text : (_profile.nomeCompleto.isNotEmpty ? _profile.nomeCompleto : 'Prestador');
    final keyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;
    return Scaffold(
      backgroundColor: AppColors.subtle,
      body: Column(
        children: <Widget>[
          ProviderHeader(pending: _pending),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: withGap(<Widget>[
                      if (_message != null) MessageBanner(text: _message!, ok: _messageOk),
                      if (AccountStore.instance.remoto) _situacao(),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          children: <Widget>[
                            ProviderAvatar(
                              initials: initialsOf(nome),
                              preview: _photo?.bytes,
                              savedPath: _profile.avatarPath,
                            ),
                            const SizedBox(height: 12),
                            TextLink(
                              fontSize: 14,
                              minHeight: 44,
                              onTap: _choosePhoto,
                              children: const <Widget>[Text('Alterar foto')],
                            ),
                            if (_photo?.original != null)
                              TextLink(
                                fontSize: 14,
                                minHeight: 36,
                                onTap: () => _choosePhoto(reenquadrar: true),
                                children: const <Widget>[Text('Ajustar o enquadramento')],
                              ),
                            FieldErrorText(_shown('foto')),
                          ],
                        ),
                      ),
                      _card('Dados pessoais', <Widget>[
                        _labeled(
                          'Nome completo',
                          _control('nomeCompleto', _nome,
                              maxLength: 120, keyboardType: TextInputType.name, capitalization: TextCapitalization.words),
                          error: _shown('nomeCompleto'),
                        ),
                        _labeled(
                          'CPF ou CNPJ',
                          _control('documento', _documento, readOnly: true),
                          error: _errors['documento'],
                        ),
                      ]),
                      _card('Endereço', <Widget>[
                        _labeled(
                          'Rua e número',
                          _control('rua', _rua, maxLength: 120, keyboardType: TextInputType.streetAddress),
                          error: _shown('rua'),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Expanded(
                                  child: _labeled('Cidade', _control('cidade', _cidade, maxLength: 60), error: _shown('cidade')),
                                ),
                                const SizedBox(width: 12),
                                SizedBox(
                                  width: 88,
                                  child: _labeled(
                                    'Estado',
                                    _control('uf', _uf,
                                        maxLength: 2,
                                        capitalization: TextCapitalization.characters,
                                        formatters: <TextInputFormatter>[_UpperCase()]),
                                  ),
                                ),
                              ],
                            ),
                            FieldErrorText(_shown('uf')),
                          ],
                        ),
                        _labeled(
                          'Complemento ou ponto de referência',
                          _control('complemento', _complemento, maxLength: 60),
                          suffix: '(opcional)',
                          error: _shown('complemento'),
                        ),
                      ]),
                      _card('Sobre o seu trabalho', <Widget>[
                        _labeled(
                          'Área de atuação',
                          AreaSelect(
                            value: _area,
                            invalid: _shown('area') != null,
                            onChanged: (value) => setState(() {
                              _area = value;
                              _serverErrors = <String, String>{..._serverErrors, 'area': ''};
                            }),
                            onClosed: () => setState(() => _touched['area'] = true),
                          ),
                          error: _shown('area'),
                        ),
                        _labeled(
                          'Breve descrição do seu trabalho',
                          _control('sobre', _sobre,
                              maxLength: _maxAbout,
                              lines: 5,
                              keyboardType: TextInputType.multiline,
                              capitalization: TextCapitalization.sentences),
                          help: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Expanded(
                                child: Text('Conte em poucas palavras o que você faz e sua experiência.',
                                    style: ts(12, color: AppColors.muted, lineHeight: 16)),
                              ),
                              const SizedBox(width: 12),
                              Text('${_sobre.text.length}/$_maxAbout', style: ts(12, color: AppColors.muted, lineHeight: 16)),
                            ],
                          ),
                          error: _shown('sobre'),
                        ),
                      ]),
                      CamposPublicos(
                        controller: _publicos,
                        area: _area,
                        mostrarErros: _touched['publicos'] ?? false,
                        onChanged: () => setState(() => _touched['publicos'] = true),
                      ),
                      OndeAtendeCampos(
                        controller: _publicos,
                        mostrarErros: _touched['publicos'] ?? false,
                        onChanged: () => setState(() => _touched['publicos'] = true),
                      ),
                      if (AccountStore.instance.remoto) const DocumentosSection(),
                      if (AccountStore.instance.remoto) ...<Widget>[
                        Text('Mudanças em dados públicos voltam para análise antes de aparecer.',
                            style: ts(12, color: AppColors.muted, lineHeight: 18)),
                        TextLink(
                          onTap: () => abrirSuporte(context),
                          children: const <Widget>[Text('Falar com a equipe')],
                        ),
                      ],
                      TextLink(onTap: _excluir, children: const <Widget>[Text('Excluir meu perfil')]),
                    ], 16, axis: Axis.vertical),
                  ),
                ),
              ),
            ),
          ),
          // Só some com o teclado aberto: no celular o campo continua em foco depois
          // que o teclado é fechado.
          if (!keyboardOpen)
            SaveBar(
              label: _pending ? 'Salvando…' : 'Salvar perfil',
              onPressed: invalid || _pending ? null : _save,
            ),
        ],
      ),
    );
  }
}

/// Deixa a sigla do estado em maiúsculas enquanto digita.
class _UpperCase extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    return newValue.copyWith(text: newValue.text.toUpperCase());
  }
}
