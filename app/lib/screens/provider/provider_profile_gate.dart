import '../../widgets/tema_escuro.dart';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../data/account_store.dart';
import '../../routes.dart';
import '../../theme.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common.dart';
import '../../widgets/recortar_foto.dart';
import '../../widgets/sheets.dart';
import '../login_screen.dart';
import 'construtor_perfil.dart';
import 'profile_edit_screen.dart';

/// /prestador/perfil: sem sessão → tela de acesso (ou, com [criar], o construtor de
/// perfil, que cria a conta no fim); com conta e sem perfil → construtor de perfil;
/// com perfil → "Meu perfil" (edição).
class ProviderProfileGate extends StatefulWidget {
  const ProviderProfileGate({super.key, this.criar = false});

  /// "Ser prestador": quem não tem conta começa direto pelo perfil.
  final bool criar;

  @override
  State<ProviderProfileGate> createState() => _ProviderProfileGateState();
}

class _ProviderProfileGateState extends State<ProviderProfileGate> {
  /// Busca o perfil de novo ao abrir, para mostrar a situação atual (aprovado...).
  late final Future<void> _atualizar = AccountStore.instance.recarregarPerfil();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _atualizar,
      builder: (context, snapshot) {
        if (AccountStore.instance.remoto && snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            backgroundColor: AppColors.subtle,
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return _conteudo(context);
      },
    );
  }

  Widget _conteudo(BuildContext context) {
    final store = AccountStore.instance;
    final documento = store.currentDocumento;
    final profile = documento == null ? null : store.profileFor(documento);
    if (documento == null || profile == null) {
      if (documento == null && !widget.criar) return const LoginScreen();
      return ConstrutorPerfilScreen(onConcluido: () => setState(() {}));
    }
    return ProfileEditScreen(
      documento: documento,
      profile: profile,
      onRemoved: () => setState(() {}),
    );
  }
}

/// Barra do topo das telas do prestador: voltar ao catálogo, "Meu perfil" e "Sair".
class ProviderHeader extends StatelessWidget implements PreferredSizeWidget {
  const ProviderHeader({super.key, this.withShadow = false, required this.pending});
  final bool withShadow;
  final bool pending;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  Future<void> _sair(BuildContext context) async {
    final confirmar = await confirmExitDialog(context);
    if (!confirmar || !context.mounted) return;
    await AccountStore.instance.logout();
    if (context.mounted) irParaInicio(context);
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Container(
      height: 56 + top,
      padding: EdgeInsets.only(top: top, left: 8, right: 8),
      decoration: BoxDecoration(
        color: AppColors.white,
        border: withShadow ? null : const Border(bottom: BorderSide(color: AppColors.border)),
        boxShadow:
            withShadow ? const <BoxShadow>[BoxShadow(color: Color(0x140F1F2A), offset: Offset(0, 1), blurRadius: 4)] : null,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: RoundIconButton(
                semanticsLabel: 'Voltar ao catálogo',
                onTap: () => voltarAoCatalogo(context),
                icon: const AppIcon('arrow', size: 22, color: AppColors.brand),
              ),
            ),
          ),
          Text('Meu perfil', style: ts(16, weight: FontWeight.w600, lineHeight: 24)),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: Pressable(
                onTap: pending ? null : () => _sair(context),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const AppIcon('logout', size: 19, color: AppColors.brand),
                      const SizedBox(width: 6),
                      Text('Sair', style: ts(14, weight: FontWeight.w600, color: AppColors.brand)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Foto escolhida na galeria, ainda não salva.
class PickedPhoto {
  const PickedPhoto({
    required this.bytes,
    required this.name,
    required this.size,
    required this.extension,
    this.original,
  });
  final Uint8List bytes;
  final String name;
  final int size;
  final String extension;

  /// A foto como veio da galeria, para poder ajustar o enquadramento de novo.
  final Uint8List? original;

  bool get validType => const <String>['jpg', 'jpeg', 'png', 'webp'].contains(extension);
}

Future<PickedPhoto?> pickProfilePhoto() async {
  // Reduz a foto na escolha: o servidor aceita até 2 MB.
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 1024,
    maxHeight: 1024,
    imageQuality: 85,
  );
  if (file == null) return null;
  final name = file.name;
  final dot = name.lastIndexOf('.');
  final extension = dot >= 0 ? name.substring(dot + 1).toLowerCase() : 'jpg';
  final bytes = await file.readAsBytes();
  return PickedPhoto(bytes: bytes, name: name, size: bytes.length, extension: extension);
}

/// Escolhe uma foto na galeria e abre o enquadramento: a pessoa arrasta e dá zoom
/// até o rosto ficar certo no círculo. Com [original], só reabre o enquadramento da
/// foto já escolhida. Devolve nulo se ela cancelar.
Future<PickedPhoto?> escolherFotoRecortada(
  BuildContext context, {
  Uint8List? original,
  int tamanho = 512,
}) async {
  var bytes = original;
  if (bytes == null) {
    final escolhida = await pickProfilePhoto();
    if (escolhida == null) return null;
    // Formato que o app não aceita: segue sem recorte e a tela mostra o aviso.
    if (!escolhida.validType) return escolhida;
    bytes = escolhida.bytes;
  }
  if (!context.mounted) return null;
  final png = await recortarFoto(context, bytes, tamanho: tamanho);
  if (png == null) return null;
  return PickedPhoto(bytes: png, name: 'foto.png', size: png.length, extension: 'png', original: bytes);
}

/// Envia a foto ao servidor (ou copia para a pasta do app) e devolve o caminho.
Future<String?> savePhoto(PickedPhoto photo) async {
  final servidor = AccountStore.instance.backend;
  if (servidor != null) return servidor.enviarFoto(photo.bytes, photo.extension);
  if (kIsWeb) return null; // a demonstração no navegador não guarda arquivos
  final dir = await getApplicationDocumentsDirectory();
  final path = '${dir.path}/avatar_${DateTime.now().millisecondsSinceEpoch}.${photo.extension}';
  await File(path).writeAsBytes(photo.bytes);
  return path;
}

/// Foto redonda de 112 px (prévia, foto salva ou iniciais).
class ProviderAvatar extends StatelessWidget {
  const ProviderAvatar({
    super.key,
    required this.initials,
    this.preview,
    this.savedPath,
    this.background = AppColors.soft,
  });

  final String initials;
  final Uint8List? preview;
  final String? savedPath;
  final Color background;

  @override
  Widget build(BuildContext context) {
    final initialsText = Center(
      child: Text(initials, style: ts(30, weight: FontWeight.w600, color: AppColors.brand)),
    );
    Widget erro(BuildContext context, Object error, StackTrace? stack) => initialsText;
    final url = AccountStore.instance.backend?.urlDaFoto(savedPath);
    Widget? foto;
    if (preview != null) {
      foto = Fotografia(child: Image.memory(preview!, width: 112, height: 112, fit: BoxFit.cover, errorBuilder: erro));
    } else if (url != null) {
      foto = Fotografia(child: Image.network(url, width: 112, height: 112, fit: BoxFit.cover, errorBuilder: erro));
    } else if (savedPath != null && !kIsWeb) {
      foto = Fotografia(child: Image.file(File(savedPath!), width: 112, height: 112, fit: BoxFit.cover, errorBuilder: erro));
    }
    return Container(
      width: 112,
      height: 112,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: ClipOval(child: foto ?? initialsText),
    );
  }
}

/// Barra fixa de baixo com o botão de salvar.
class SaveBar extends StatelessWidget {
  const SaveBar({super.key, required this.label, required this.onPressed, this.message});
  final String label;
  final VoidCallback? onPressed;
  final Widget? message;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(16, 12, 16, bottom > 12 ? bottom : 12),
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (message != null) ...<Widget>[message!, const SizedBox(height: 12)],
          AppButton(
            expand: true,
            minHeight: 52,
            fontSize: 16,
            disabledBackground: AppColors.border,
            disabledForeground: AppColors.muted,
            onPressed: onPressed,
            children: <Widget>[Text(label)],
          ),
        ],
      ),
    );
  }
}
