import 'package:flutter/material.dart';

import '../data/account_store.dart';
import '../data/models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/inputs.dart';

const Map<String, String> _assuntos = <String, String>{
  'DUVIDA': 'Dúvida',
  'CADASTRO': 'Meu cadastro',
  'PROBLEMA_TECNICO': 'Problema no app',
  'SUGESTAO': 'Sugestão',
  'DENUNCIA': 'Denúncia',
  'OUTRO': 'Outro assunto',
};

/// Abre um chamado para a equipe. Ele aparece na tela de Suporte do painel.
/// Com [denunciado], é uma denúncia contra aquele perfil.
Future<void> abrirSuporte(BuildContext context, {Pro? denunciado}) async {
  if (!AccountStore.instance.remoto) return;
  final enviado = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => _Formulario(denunciado: denunciado),
  );
  if ((enviado ?? false) && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Mensagem enviada. A equipe vai analisar.')),
    );
  }
}

class _Formulario extends StatefulWidget {
  const _Formulario({this.denunciado});
  final Pro? denunciado;

  @override
  State<_Formulario> createState() => _FormularioState();
}

class _FormularioState extends State<_Formulario> {
  late String _categoria = widget.denunciado == null ? 'DUVIDA' : 'DENUNCIA';
  final TextEditingController _mensagem = TextEditingController();
  final TextEditingController _contato = TextEditingController();
  final FocusNode _mensagemFocus = FocusNode();
  final FocusNode _contatoFocus = FocusNode();
  bool _enviando = false;
  String? _erro;

  @override
  void dispose() {
    _mensagem.dispose();
    _contato.dispose();
    _mensagemFocus.dispose();
    _contatoFocus.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (_mensagem.text.trim().length < 5) {
      setState(() => _erro = 'Escreva sua mensagem.');
      return;
    }
    setState(() {
      _enviando = true;
      _erro = null;
    });
    final store = AccountStore.instance;
    final denunciado = widget.denunciado;
    final documento = store.currentDocumento;
    try {
      await store.backend!.abrirChamado(
        categoria: _categoria,
        assunto: denunciado == null ? _assuntos[_categoria]! : 'Denúncia: ${denunciado.name}',
        mensagem: _mensagem.text.trim(),
        dispositivo: store.deviceId,
        nome: documento == null ? null : store.accountName(documento),
        contato: _contato.text.trim(),
        prestadorDenunciado: denunciado?.id,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _enviando = false;
        _erro = traduzirErro(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final denunciado = widget.denunciado;
    return Dialog(
      backgroundColor: AppColors.white,
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(denunciado == null ? 'Falar com a equipe' : 'Denunciar ${denunciado.name}',
                  style: ts(18, weight: FontWeight.w700, lineHeight: 24)),
              const SizedBox(height: 14),
              if (denunciado == null) ...<Widget>[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final a in _assuntos.entries)
                      if (a.key != 'DENUNCIA')
                        AppChip(
                          active: _categoria == a.key,
                          onTap: () => setState(() => _categoria = a.key),
                          children: <Widget>[Text(a.value)],
                        ),
                  ],
                ),
                const SizedBox(height: 14),
              ],
              ControlField(
                controller: _mensagem,
                focusNode: _mensagemFocus,
                hint: 'Conte o que aconteceu',
                minLines: 4,
                maxLines: 4,
                maxLength: 2000,
                minHeight: 110,
                textCapitalization: TextCapitalization.sentences,
              ),
              const SizedBox(height: 10),
              ControlField(
                controller: _contato,
                focusNode: _contatoFocus,
                hint: 'WhatsApp para resposta (opcional)',
                maxLength: 120,
                keyboardType: TextInputType.phone,
              ),
              FieldErrorText(_erro),
              const SizedBox(height: 14),
              AppButton(
                expand: true,
                onPressed: _enviando ? null : _enviar,
                children: <Widget>[Text(_enviando ? 'Enviando…' : 'Enviar')],
              ),
              const SizedBox(height: 4),
              TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
            ],
          ),
        ),
      ),
    );
  }
}
