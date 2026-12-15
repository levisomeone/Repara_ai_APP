import '../../widgets/tema_escuro.dart';
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../data/account_store.dart';
import '../../data/documentos.dart';
import '../../theme.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common.dart';
import '../../widgets/inputs.dart';
import '../../widgets/sheets.dart';
import '../../widgets/visualizador.dart';

const List<Color> _coresSituacao = <Color>[Color(0xFF8A5A00), AppColors.teal, AppColors.error];

Color _corDaSituacao(SituacaoDocumento s) => _coresSituacao[s.index];
Color _fundoDaSituacao(SituacaoDocumento s) => switch (s) {
      SituacaoDocumento.pendente => const Color(0xFFFFF4CC),
      SituacaoDocumento.aprovado => AppColors.okBg,
      SituacaoDocumento.rejeitado => AppColors.errorBg,
    };

String _avisoDaSituacao(MeuDocumento d) => switch (d.situacao) {
      SituacaoDocumento.pendente => 'Em análise: ainda não aparece no seu perfil.',
      SituacaoDocumento.aprovado => 'Aprovado: os clientes veem este item no seu perfil.',
      SituacaoDocumento.rejeitado => 'Não aprovado${(d.motivo ?? '').isEmpty ? '.' : ': ${d.motivo}'}',
    };

/// "Portfólio, certificados e formação" do "Meu perfil": até 5 itens, cada um
/// com situação (em análise, aprovado ou recusado pela equipe).
class DocumentosSection extends StatefulWidget {
  const DocumentosSection({super.key});

  @override
  State<DocumentosSection> createState() => _DocumentosSectionState();
}

class _DocumentosSectionState extends State<DocumentosSection> {
  List<MeuDocumento>? _docs;
  String? _erro;
  String? _aviso;
  Timer? _avisoTimer;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _avisoTimer?.cancel();
    super.dispose();
  }

  Future<void> _carregar() async {
    final servidor = AccountStore.instance.backend;
    if (servidor == null) return;
    setState(() => _erro = null);
    try {
      final docs = await servidor.meusDocumentos();
      if (mounted) setState(() => _docs = docs);
    } catch (erro) {
      if (mounted) setState(() => _erro = traduzirErro(erro));
    }
  }

  void _mostrarAviso(String texto) {
    _avisoTimer?.cancel();
    setState(() => _aviso = texto);
    _avisoTimer = Timer(const Duration(seconds: 6), () {
      if (mounted) setState(() => _aviso = null);
    });
  }

  Future<void> _adicionar() async {
    final enviado = await showReparaSheet<bool>(
      context,
      (_) => NovoDocumentoSheet(
        onSalvar: (item) => AccountStore.instance.backend!.enviarDocumento(
          bytes: item.bytes,
          extensao: item.extensao,
          tipo: item.tipo,
          titulo: item.titulo,
          descricao: item.descricao,
        ),
      ),
    );
    if (enviado != true || !mounted) return;
    _mostrarAviso('Enviado! A equipe vai analisar e avisamos aqui quando for aprovado.');
    await _carregar();
  }

  Future<void> _abrir(MeuDocumento doc) async {
    final apagar = await showReparaSheet<bool>(context, (_) => _DetalheDocumento(doc: doc));
    if (apagar != true || !mounted) return;
    try {
      await AccountStore.instance.backend!.apagarDocumento(doc);
      if (!mounted) return;
      _mostrarAviso('Item apagado. Você já pode enviar outro.');
    } catch (erro) {
      if (mounted) _mostrarAviso(traduzirErro(erro));
    }
    await _carregar();
  }

  @override
  Widget build(BuildContext context) {
    final docs = _docs;
    final usados = docs?.length ?? 0;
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
          Row(
            children: <Widget>[
              Expanded(
                child: Text('Portfólio, certificados e formação', style: ts(16, weight: FontWeight.w600, lineHeight: 24)),
              ),
              if (docs != null)
                Text('$usados de $kMaxDocumentos', style: ts(13, weight: FontWeight.w600, color: AppColors.muted)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Mostre trabalhos que já fez e comprovantes de cursos. Cada item passa pela análise da equipe '
            'antes de aparecer para os clientes. Evite imagens com CPF, endereço ou outros dados pessoais.',
            style: ts(13, color: AppColors.muted, lineHeight: 19),
          ),
          const SizedBox(height: 14),
          if (_aviso != null) ...<Widget>[MessageBanner(text: _aviso!, ok: true), const SizedBox(height: 12)],
          if (_erro != null) ...<Widget>[
            MessageBanner(text: _erro!, ok: false),
            const SizedBox(height: 4),
            TextLink(onTap: _carregar, children: const <Widget>[Text('Tentar de novo')]),
          ] else if (docs == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: Spinner(size: 26, color: AppColors.brand)),
            )
          else
            LayoutBuilder(
              builder: (context, caixa) {
                const espaco = 10.0;
                final lado = (caixa.maxWidth - espaco * 2) / 3;
                return Wrap(
                  spacing: espaco,
                  runSpacing: espaco,
                  children: <Widget>[
                    for (final doc in docs) _Miniatura(doc: doc, lado: lado, onTap: () => _abrir(doc)),
                    if (usados < kMaxDocumentos) _Adicionar(lado: lado, onTap: _adicionar),
                  ],
                );
              },
            ),
          if (docs != null && usados >= kMaxDocumentos) ...<Widget>[
            const SizedBox(height: 10),
            Text('Você usou os $kMaxDocumentos espaços. Apague um item para enviar outro.',
                style: ts(12, color: AppColors.muted, lineHeight: 16)),
          ],
        ],
      ),
    );
  }
}

class _Miniatura extends StatelessWidget {
  const _Miniatura({required this.doc, required this.lado, required this.onTap});
  final MeuDocumento doc;
  final double lado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final url = doc.url;
    return Pressable(
      onTap: onTap,
      child: Semantics(
        button: true,
        label: '${doc.tipo.rotulo}: ${doc.titulo}. ${doc.situacao.rotulo}',
        child: SizedBox(
          width: lado,
          height: lado,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                ColoredBox(
                  color: AppColors.soft,
                  child: url == null
                      ? const Center(child: AppIcon('camera', size: 24, color: AppColors.muted))
                      : Fotografia(child: Image.network(
                          url,
                          fit: BoxFit.cover,
                          cacheWidth: 360,
                          errorBuilder: (context, erro, pilha) =>
                              const Center(child: AppIcon('alert', size: 24, color: AppColors.muted)),
                        )),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(8, 14, 8, 6),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[Color(0x00000000), Color(0xB3000000)],
                      ),
                    ),
                    child: Text(
                      doc.titulo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ts(11, weight: FontWeight.w600, color: AppColors.white),
                    ),
                  ),
                ),
                Positioned(
                  left: 6,
                  top: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: _fundoDaSituacao(doc.situacao),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      doc.situacao.rotulo,
                      style: ts(10, weight: FontWeight.w700, color: _corDaSituacao(doc.situacao)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Adicionar extends StatelessWidget {
  const _Adicionar({required this.lado, required this.onTap});
  final double lado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Semantics(
        button: true,
        label: 'Adicionar item ao portfólio',
        child: Container(
          width: lado,
          height: lado,
          decoration: BoxDecoration(
            color: AppColors.subtle,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.brand.withValues(alpha: 0.45), width: 1.5),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              const AppIcon('camera', size: 24, color: AppColors.brand),
              const SizedBox(height: 6),
              Text('Adicionar', style: ts(12, weight: FontWeight.w600, color: AppColors.brand)),
            ],
          ),
        ),
      ),
    );
  }
}

// -------------------------------------------------------------- Painéis

/// Caixa branca de painel que sobe de baixo e acompanha o teclado.
class _Painel extends StatelessWidget {
  const _Painel({required this.titulo, required this.conteudo, this.rodape});
  final String titulo;
  final Widget conteudo;
  final Widget? rodape;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SheetBody(
        title: titulo,
        onClose: () => Navigator.of(context).pop(),
        content: conteudo,
        footer: rodape,
        maxWidth: 480,
      ),
    );
  }
}

/// Foto que o prestador escolheu, ainda não enviada.
Future<PickedDocumento?> escolherImagemDeDocumento() async {
  final arquivo = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    // Reduz na escolha: o servidor aceita até 3 MB e uma tela de celular não precisa de mais que isso.
    maxWidth: 1600,
    maxHeight: 1600,
    imageQuality: 80,
  );
  if (arquivo == null) return null;
  final bytes = await arquivo.readAsBytes();
  final nome = arquivo.name.toLowerCase();
  final ponto = nome.lastIndexOf('.');
  final ext = ponto >= 0 ? nome.substring(ponto + 1) : 'jpg';
  return PickedDocumento(
      bytes: bytes, extensao: extensaoDeImagem('.$ext'), tipoValido: const <String>['jpg', 'jpeg', 'png', 'webp'].contains(ext));
}

class PickedDocumento {
  const PickedDocumento({required this.bytes, required this.extensao, required this.tipoValido});
  final Uint8List bytes;
  final String extensao;
  final bool tipoValido;
}

/// O que a pessoa preencheu no painel "Novo item".
class NovoItemDocumento {
  const NovoItemDocumento({
    required this.tipo,
    required this.titulo,
    required this.bytes,
    required this.extensao,
    this.descricao,
  });
  final TipoDocumento tipo;
  final String titulo;
  final String? descricao;
  final Uint8List bytes;
  final String extensao;
}

/// Painel "Novo item" (tipo, imagem, nome e descrição). [onSalvar] decide o que
/// fazer com o item: no "Meu perfil" envia na hora; no cadastro só guarda até a
/// conta existir. Se lançar erro, a mensagem aparece no painel.
class NovoDocumentoSheet extends StatefulWidget {
  const NovoDocumentoSheet({
    super.key,
    required this.onSalvar,
    this.rotuloDoBotao = 'Enviar para análise',
    this.inicial,
  });
  final Future<void> Function(NovoItemDocumento item) onSalvar;
  final String rotuloDoBotao;

  /// Para editar um item ainda não enviado (cadastro).
  final NovoItemDocumento? inicial;

  @override
  State<NovoDocumentoSheet> createState() => _NovoDocumentoState();
}

class _NovoDocumentoState extends State<NovoDocumentoSheet> {
  final TextEditingController _titulo = TextEditingController();
  final TextEditingController _descricao = TextEditingController();
  final FocusNode _focoTitulo = FocusNode();
  final FocusNode _focoDescricao = FocusNode();

  late TipoDocumento _tipo = widget.inicial?.tipo ?? TipoDocumento.certificado;
  late PickedDocumento? _imagem = widget.inicial == null
      ? null
      : PickedDocumento(bytes: widget.inicial!.bytes, extensao: widget.inicial!.extensao, tipoValido: true);
  bool _tentou = false;
  bool _enviando = false;
  String? _erroServidor;

  @override
  void initState() {
    super.initState();
    _titulo.text = widget.inicial?.titulo ?? '';
    _descricao.text = widget.inicial?.descricao ?? '';
  }

  @override
  void dispose() {
    _titulo.dispose();
    _descricao.dispose();
    _focoTitulo.dispose();
    _focoDescricao.dispose();
    super.dispose();
  }

  String? get _erroImagem {
    final i = _imagem;
    if (i == null) return 'Escolha uma imagem.';
    if (!i.tipoValido) return 'Use uma imagem JPG, PNG ou WebP.';
    if (i.bytes.length > kMaxBytesDocumento) {
      return 'A imagem passou de 3 MB. Escolha uma menor.';
    }
    return null;
  }

  String? get _erroTitulo {
    final t = _titulo.text.trim();
    if (t.length < 2) return 'Escreva o nome do item.';
    if (t.length > 80) return 'Use até 80 caracteres.';
    return null;
  }

  Future<void> _escolher() async {
    final imagem = await escolherImagemDeDocumento();
    if (!mounted || imagem == null) return;
    setState(() {
      _imagem = imagem;
      _erroServidor = null;
    });
  }

  Future<void> _enviar() async {
    setState(() => _tentou = true);
    if (_erroImagem != null || _erroTitulo != null || _enviando) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _enviando = true;
      _erroServidor = null;
    });
    try {
      await widget.onSalvar(NovoItemDocumento(
        tipo: _tipo,
        titulo: _titulo.text.trim(),
        descricao: _descricao.text.trim().isEmpty ? null : _descricao.text.trim(),
        bytes: _imagem!.bytes,
        extensao: _imagem!.extensao,
      ));
      if (mounted) Navigator.of(context).pop(true);
    } catch (erro) {
      if (mounted) {
        setState(() {
          _enviando = false;
          _erroServidor = traduzirErro(erro);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final imagem = _imagem;
    return _Painel(
      titulo: 'Novo item',
      rodape: AppButton(
        expand: true,
        onPressed: _enviando ? null : _enviar,
        children: <Widget>[
          if (_enviando) const Spinner(color: AppColors.white),
          Text(_enviando ? 'Enviando…' : widget.rotuloDoBotao),
        ],
      ),
      conteudo: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (_erroServidor != null) ...<Widget>[MessageBanner(text: _erroServidor!, ok: false), const SizedBox(height: 14)],
          const FieldLabel('O que é?'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final t in TipoDocumento.values)
                AppChip(
                  active: _tipo == t,
                  fontSize: 13,
                  onTap: () => setState(() => _tipo = t),
                  children: <Widget>[Text(t.rotulo)],
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(_tipo.dica, style: ts(12, color: AppColors.muted, lineHeight: 16)),
          const SizedBox(height: 16),
          const FieldLabel('Imagem'),
          const SizedBox(height: 8),
          Pressable(
            onTap: _escolher,
            child: Semantics(
              button: true,
              label: imagem == null ? 'Escolher imagem' : 'Trocar imagem',
              child: Container(
                height: 150,
                decoration: BoxDecoration(
                  color: AppColors.subtle,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _tentou && _erroImagem != null ? AppColors.error : AppColors.border,
                    width: 1.5,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: imagem == null
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          const AppIcon('camera', size: 28, color: AppColors.brand),
                          const SizedBox(height: 8),
                          Text('Escolher da galeria', style: ts(14, weight: FontWeight.w600, color: AppColors.brand)),
                          const SizedBox(height: 2),
                          Text('JPG, PNG ou WebP', style: ts(12, color: AppColors.muted)),
                        ],
                      )
                    : Stack(
                        fit: StackFit.expand,
                        children: <Widget>[
                          Fotografia(child: Image.memory(imagem.bytes, fit: BoxFit.cover, errorBuilder: (c, e, s) => const SizedBox())),
                          Positioned(
                            right: 8,
                            bottom: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: const Color(0xB3000000),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text('Trocar', style: ts(12, weight: FontWeight.w600, color: AppColors.white)),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
          FieldErrorText(_tentou ? _erroImagem : null),
          const SizedBox(height: 16),
          FieldLabel(_tipo.rotuloDoNome),
          const SizedBox(height: 6),
          ControlField(
            controller: _titulo,
            focusNode: _focoTitulo,
            hint: _tipo.exemploDoNome,
            maxLength: 80,
            invalid: _tentou && _erroTitulo != null,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            onChanged: (_) => setState(() {}),
          ),
          FieldErrorText(_tentou ? _erroTitulo : null),
          const SizedBox(height: 6),
          Text('Este texto aparece junto da imagem no seu perfil. Escreva do mesmo jeito que está no documento.',
              style: ts(12, color: AppColors.muted, lineHeight: 16)),
          const SizedBox(height: 16),
          const FieldLabel('Descrição', suffix: '(opcional)'),
          const SizedBox(height: 6),
          ControlField(
            controller: _descricao,
            focusNode: _focoDescricao,
            hint: 'Ex.: Senai, 2023, 40 horas',
            maxLength: 300,
            minLines: 3,
            maxLines: 3,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
          ),
        ],
      ),
    );
  }
}

/// Um item do próprio prestador: imagem grande, situação e botão de apagar.
class _DetalheDocumento extends StatelessWidget {
  const _DetalheDocumento({required this.doc});
  final MeuDocumento doc;

  Future<void> _confirmarApagar(BuildContext context) async {
    final apagar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.white,
        title: Text('Apagar este item?', style: ts(16, weight: FontWeight.w700)),
        content: Text('"${doc.titulo}" sai do seu perfil e a imagem é apagada.', style: ts(14, lineHeight: 20)),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text('Apagar', style: ts(14, weight: FontWeight.w600, color: AppColors.error)),
          ),
        ],
      ),
    );
    if (apagar == true && context.mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final url = doc.url;
    final descricao = doc.descricao;
    return _Painel(
      titulo: doc.tipo.rotulo,
      rodape: AppButton(
        kind: ButtonKind.outline,
        expand: true,
        onPressed: () => _confirmarApagar(context),
        children: const <Widget>[AppIcon('trash', size: 19, color: AppColors.brand), Text('Apagar item')],
      ),
      conteudo: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (url != null)
            Pressable(
              onTap: () => abrirVisualizador(
                context,
                <ItemDeImagem>[
                  ItemDeImagem(
                    url: url,
                    titulo: doc.titulo,
                    rotulo: doc.tipo.rotulo,
                    descricao: descricao,
                    aviso: _avisoDaSituacao(doc),
                  ),
                ],
              ),
              child: Semantics(
                button: true,
                label: 'Ver imagem em tela cheia',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    height: 220,
                    color: AppColors.soft,
                    child: Fotografia(child: Image.network(
                      url,
                      fit: BoxFit.contain,
                      errorBuilder: (c, e, s) => const Center(child: AppIcon('alert', size: 28, color: AppColors.muted)),
                    )),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 14),
          Text(doc.titulo, style: ts(16, weight: FontWeight.w600, lineHeight: 22)),
          if (descricao != null && descricao.isNotEmpty) ...<Widget>[
            const SizedBox(height: 4),
            Text(descricao, style: ts(14, color: AppColors.secondary, lineHeight: 21)),
          ],
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: _fundoDaSituacao(doc.situacao), borderRadius: BorderRadius.circular(12)),
            child: Text(
              _avisoDaSituacao(doc),
              style: ts(13, weight: FontWeight.w500, color: _corDaSituacao(doc.situacao), lineHeight: 19),
            ),
          ),
        ],
      ),
    );
  }
}
