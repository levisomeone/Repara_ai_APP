import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';

import '../data/account_store.dart';
import '../data/text_utils.dart';
import '../routes.dart';
import '../theme.dart';
import '../widgets/app_icon.dart';
import '../widgets/common.dart';
import '../widgets/inputs.dart';
import '../widgets/logo_mark.dart';
import 'suporte_sheet.dart';
import 'termo_conta.dart';

enum LoginMode { entrar, criar }

/// "Acesse seu perfil" (provider-login.tsx): entrar ou criar conta de prestador.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.initialMode = LoginMode.entrar});
  final LoginMode initialMode;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late LoginMode _mode = widget.initialMode;

  final TextEditingController _nome = TextEditingController();
  final TextEditingController _documento = TextEditingController();
  final TextEditingController _endereco = TextEditingController();
  final TextEditingController _senha = TextEditingController();
  final FocusNode _nomeFocus = FocusNode();
  final FocusNode _documentoFocus = FocusNode();
  final FocusNode _enderecoFocus = FocusNode();
  final FocusNode _senhaFocus = FocusNode();

  bool _lgpd = false;
  late final TapGestureRecognizer _termoTap = TapGestureRecognizer()..onTap = () => mostrarTermoConta(context);
  bool _showPassword = false;
  bool _pending = false;

  // Cada aba guarda o próprio resultado, como no Make.
  String? _loginError;
  String? _createError;
  Map<String, String> _createFieldErrors = <String, String>{};

  @override
  void dispose() {
    _termoTap.dispose();
    for (final c in <TextEditingController>[_nome, _documento, _endereco, _senha]) {
      c.dispose();
    }
    for (final f in <FocusNode>[_nomeFocus, _documentoFocus, _enderecoFocus, _senhaFocus]) {
      f.dispose();
    }
    super.dispose();
  }

  Map<String, String> get _errors => _mode == LoginMode.criar ? _createFieldErrors : const <String, String>{};
  String? get _error => _mode == LoginMode.entrar ? _loginError : _createError;

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (_pending) return;
    setState(() => _pending = true);
    if (_mode == LoginMode.entrar) {
      await _login();
    } else {
      await _create();
    }
    if (mounted) setState(() => _pending = false);
  }

  Future<void> _login() async {
    final documento = onlyDigits(_documento.text);
    final senha = _senha.text;
    if (!isValidCpfCnpj(documento) || senha.isEmpty) {
      setState(() => _loginError = 'Informe um CPF/CNPJ válido e a sua senha.');
      return;
    }
    final result = await AccountStore.instance.login(documento, senha);
    if (!mounted) return;
    if (!result.ok) {
      setState(() => _loginError = result.error);
      return;
    }
    setState(() => _loginError = null);
    irParaCatalogo(context);
  }

  Future<void> _create() async {
    final nome = _nome.text.trim();
    final documento = onlyDigits(_documento.text);
    final senha = _senha.text;
    final endereco = _endereco.text.replaceAll(RegExp(r'\s+'), ' ').trim();
    final errors = <String, String>{};
    if (nome.length < 3) errors['nome'] = 'Informe seu nome completo.';
    if (!isValidCpfCnpj(documento)) errors['documento'] = 'Informe um CPF ou CNPJ válido.';
    if (endereco.length < 8 || endereco.length > 220) errors['endereco'] = 'Informe seu endereço completo.';
    if (senha.length < 8) errors['senha'] = 'Crie uma senha com pelo menos 8 caracteres.';
    if (!_lgpd) errors['consentimentoLgpd'] = 'Aceite os termos de privacidade e LGPD para continuar.';
    if (errors.isNotEmpty) {
      setState(() {
        _createFieldErrors = errors;
        _createError = 'Revise os campos destacados.';
      });
      return;
    }

    final store = AccountStore.instance;
    final created = await store.createAccount(
      nome: nome,
      documento: documento,
      senha: senha,
      endereco: endereco,
    );
    if (!mounted) return;
    if (!created.ok) {
      setState(() {
        _createFieldErrors = <String, String>{};
        _createError = created.error;
      });
      return;
    }
    setState(() {
      _createFieldErrors = <String, String>{};
      _createError = null;
    });
    // Conta criada: quem só quer contratar já pode usar o catálogo. Quem quiser
    // divulgar o próprio trabalho toca em "Ser prestador" e monta o perfil.
    irParaCatalogo(context);
  }

  Widget _input({
    required TextEditingController controller,
    required FocusNode focusNode,
    required String hint,
    String? errorKey,
    TextInputType? keyboardType,
    List<TextInputFormatter>? formatters,
    bool obscure = false,
    Widget? suffix,
    TextInputAction action = TextInputAction.next,
  }) {
    final invalid = errorKey != null && _errors[errorKey] != null;
    return FieldShell(
      focusNode: focusNode,
      height: 52,
      radius: 20,
      invalid: invalid,
      ringWidth: 4,
      ringColor: AppColors.soft,
      padding: EdgeInsets.only(left: 16, right: suffix != null ? 4 : 16),
      child: Row(
        children: <Widget>[
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              obscureText: obscure,
              keyboardType: keyboardType,
              textInputAction: action,
              inputFormatters: formatters,
              onSubmitted: action == TextInputAction.done ? (_) => _submit() : null,
              style: ts(16, lineHeight: 24),
              cursorColor: AppColors.brand,
              decoration: bareInput(hint: hint),
            ),
          ),
          if (suffix != null) suffix,
        ],
      ),
    );
  }

  Widget _fieldError(String key) => FieldErrorText(_errors[key]);

  @override
  Widget build(BuildContext context) {
    final criar = _mode == LoginMode.criar;
    return Scaffold(
      backgroundColor: AppColors.subtle,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 448),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      const LogoMark(size: 48),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('Repara aí!', style: ts(20, weight: FontWeight.w700, color: AppColors.brand, lineHeight: 28)),
                          Text('Sua conta Repara aí!', style: ts(12, color: AppColors.muted, lineHeight: 16)),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppColors.border),
                      boxShadow: const <BoxShadow>[
                        BoxShadow(color: Color(0x0F0F1F2A), offset: Offset(0, 1), blurRadius: 2),
                        BoxShadow(color: Color(0x0F0F1F2A), offset: Offset(0, 4), blurRadius: 12),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Text('Acesse seu perfil', style: ts(24, weight: FontWeight.w700, lineHeight: 32, letterSpacing: -0.6)),
                        const SizedBox(height: 8),
                        Text(
                          'Entre ou crie sua conta. Quem quer divulgar o próprio trabalho monta o perfil de prestador depois, em "Ser prestador".',
                          style: ts(14, color: AppColors.secondary, lineHeight: 24),
                        ),
                        const SizedBox(height: 24),
                        _tabs(),
                        const SizedBox(height: 24),
                        ..._form(criar),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Pressable(
                    onTap: () => voltarAoCatalogo(context),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      alignment: Alignment.center,
                      child: Text(
                        'Ver catálogo público',
                        style: ts(14, weight: FontWeight.w600, color: AppColors.brand, decoration: TextDecoration.underline),
                      ),
                    ),
                  ),
                  if (AccountStore.instance.remoto)
                    Center(
                      child: TextLink(
                        fontSize: 14,
                        minHeight: 44,
                        onTap: () => abrirSuporte(context),
                        children: const <Widget>[AppIcon('info', size: 17, color: AppColors.brand), Text('Ajuda e suporte')],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tabs() {
    Widget tab(LoginMode mode, String label) {
      final active = _mode == mode;
      return Expanded(
        child: Pressable(
          onTap: () => setState(() => _mode = mode),
          semanticsLabel: label,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            constraints: const BoxConstraints(minHeight: 36),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? AppColors.white : AppColors.transparent,
              borderRadius: BorderRadius.circular(10),
              boxShadow: active
                  ? const <BoxShadow>[
                      BoxShadow(color: Color(0x1A000000), offset: Offset(0, 1), blurRadius: 3),
                      BoxShadow(color: Color(0x1A000000), offset: Offset(0, 1), blurRadius: 2, spreadRadius: -1),
                    ]
                  : const <BoxShadow>[],
            ),
            child: Text(label, style: ts(14, weight: FontWeight.w600, color: active ? AppColors.brand : AppColors.muted)),
          ),
        ),
      );
    }

    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: AppColors.subtle, borderRadius: BorderRadius.circular(12)),
      child: Row(children: <Widget>[tab(LoginMode.entrar, 'Entrar'), tab(LoginMode.criar, 'Criar conta')]),
    );
  }

  List<Widget> _form(bool criar) {
    final children = <Widget>[];
    void add(Widget widget) {
      if (children.isNotEmpty) children.add(const SizedBox(height: 16));
      children.add(widget);
    }

    if (criar) {
      add(Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _input(
              controller: _nome,
              focusNode: _nomeFocus,
              hint: 'Nome completo',
              errorKey: 'nome',
              keyboardType: TextInputType.name),
          _fieldError('nome'),
        ],
      ));
    }
    add(Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _input(
          controller: _documento,
          focusNode: _documentoFocus,
          hint: 'CPF ou CNPJ',
          errorKey: 'documento',
          keyboardType: TextInputType.number,
          formatters: <TextInputFormatter>[CpfCnpjFormatter()],
        ),
        _fieldError('documento'),
      ],
    ));
    if (criar) {
      add(Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ControlField(
            controller: _endereco,
            focusNode: _enderecoFocus,
            hint: 'Endereço (rua, número, bairro e cidade)',
            invalid: _errors['endereco'] != null,
            minLines: 2,
            maxLines: 2,
            maxLength: 220,
            keyboardType: TextInputType.streetAddress,
            textInputAction: TextInputAction.next,
            inputFormatters: <TextInputFormatter>[noNewLines],
          ),
          _fieldError('endereco'),
        ],
      ));
    }
    add(Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _input(
          controller: _senha,
          focusNode: _senhaFocus,
          hint: 'Senha',
          errorKey: 'senha',
          obscure: !_showPassword,
          keyboardType: TextInputType.visiblePassword,
          action: TextInputAction.done,
          suffix: RoundIconButton(
            size: 48,
            semanticsLabel: _showPassword ? 'Ocultar senha' : 'Mostrar senha',
            onTap: () => setState(() => _showPassword = !_showPassword),
            icon: AppIcon(_showPassword ? 'eye-off' : 'eye-login', size: 20, strokeWidth: 2, color: AppColors.brand),
          ),
        ),
        _fieldError('senha'),
      ],
    ));
    if (criar) {
      add(Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Pressable(
            scale: 1,
            onTap: () => setState(() => _lgpd = !_lgpd),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.subtle, borderRadius: BorderRadius.circular(12)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: CheckMark(checked: _lgpd, invalid: _errors['consentimentoLgpd'] != null),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        style: ts(14, color: AppColors.secondary, lineHeight: 24),
                        children: <InlineSpan>[
                          const TextSpan(text: 'Li e aceito os '),
                          TextSpan(
                            text: 'termos de privacidade',
                            style: ts(14,
                                weight: FontWeight.w600,
                                color: AppColors.brand,
                                lineHeight: 24,
                                decoration: TextDecoration.underline),
                            recognizer: _termoTap,
                          ),
                          const TextSpan(text: ' e autorizo o tratamento de dados para criação do meu perfil'),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          _fieldError('consentimentoLgpd'),
        ],
      ));
    }
    final error = _error;
    if (error != null) add(MessageBanner(text: error, ok: false));
    add(AppButton(
      expand: true,
      minHeight: 52,
      fontSize: 16,
      disabledBackground: AppColors.border,
      disabledForeground: AppColors.muted,
      onPressed: _pending ? null : _submit,
      children: <Widget>[Text(_pending ? 'Aguarde…' : (criar ? 'Criar conta' : 'Entrar'))],
    ));
    return children;
  }
}
