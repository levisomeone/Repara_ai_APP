import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/catalog_data.dart';
import '../theme.dart';
import 'app_icon.dart';
import 'common.dart';

/// Fundo escuro + painel que sobe de baixo (.sheet-overlay + .bottom-sheet).
class SheetOverlay extends StatelessWidget {
  const SheetOverlay({super.key, required this.animation, required this.onDismiss, required this.child});

  final Animation<double> animation;
  final VoidCallback onDismiss;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final fade = CurvedAnimation(parent: animation, curve: const Interval(0, 0.66));
    final slide = Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero)
        .animate(CurvedAnimation(parent: animation, curve: Curves.easeOut));
    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onDismiss,
            child: FadeTransition(opacity: fade, child: const ColoredBox(color: AppColors.overlay)),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: SlideTransition(position: slide, child: child),
        ),
      ],
    );
  }
}

/// Caixa branca do painel, com a alça, o título e o botão de fechar.
class SheetBody extends StatelessWidget {
  const SheetBody({
    super.key,
    required this.title,
    required this.onClose,
    required this.content,
    this.footer,
    this.maxWidth = 560,
    this.maxHeightFactor = 0.88,
    this.fixedHeight,
    this.dragThreshold = 110,
    this.titleStyle,
    this.headingPadding = const EdgeInsets.fromLTRB(20, 5, 16, 6),
    this.contentPadding = const EdgeInsets.fromLTRB(20, 4, 20, 20),
    this.handleArea = false,
    this.closeButtonSize = 44,
    this.closeIconSize = 21,
    this.scrollContent = true,
  });

  final String title;
  final VoidCallback onClose;
  final Widget content;
  final Widget? footer;
  final double maxWidth;
  final double maxHeightFactor;
  final double? fixedHeight;
  final double dragThreshold;
  final TextStyle? titleStyle;
  final EdgeInsets headingPadding;
  final EdgeInsets contentPadding;

  /// Alça numa faixa de 24 px que também serve para arrastar (painel de localização).
  final bool handleArea;
  final double closeButtonSize;
  final double closeIconSize;
  final bool scrollContent;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final maxHeight = media.size.height * maxHeightFactor;
    double dragged = 0;

    Widget handle = Container(
      width: 36,
      height: 4,
      decoration: BoxDecoration(color: const Color(0xFFC6D2D8), borderRadius: BorderRadius.circular(5)),
    );
    handle = handleArea
        ? SizedBox(height: 24, width: double.infinity, child: Center(child: handle))
        : Padding(padding: const EdgeInsets.only(bottom: 5), child: handle);

    Widget body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragStart: (_) => dragged = 0,
          onVerticalDragUpdate: (details) => dragged += details.delta.dy,
          onVerticalDragEnd: (_) {
            if (dragged > dragThreshold) onClose();
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(child: handle),
              Padding(
                padding: headingPadding,
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        title,
                        style: titleStyle ?? ts(20, weight: FontWeight.w600, lineHeight: 24, letterSpacing: -0.35),
                      ),
                    ),
                    RoundIconButton(
                      size: closeButtonSize,
                      semanticsLabel: 'Fechar',
                      onTap: onClose,
                      icon: AppIcon('x', size: closeIconSize, color: AppColors.brand),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Flexible(
          child: scrollContent
              ? SingleChildScrollView(padding: contentPadding, child: content)
              : Padding(padding: contentPadding, child: content),
        ),
        if (footer != null)
          Container(
            decoration: const BoxDecoration(
              color: AppColors.white,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            padding: EdgeInsets.fromLTRB(20, 16, 20, math.max(20, media.padding.bottom)),
            child: footer,
          ),
      ],
    );

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight),
      // AnimatedSize e não AnimatedContainer: ao ganhar altura fixa (campo de texto
      // em foco), o AnimatedContainer tentava animar de "sem limite" para um valor
      // fixo e quebrava com uma tela vermelha.
      child: AnimatedSize(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
        alignment: Alignment.bottomCenter,
        child: Container(
          height: fixedHeight,
          width: double.infinity,
          padding: EdgeInsets.only(top: handleArea ? 0 : 10),
          decoration: const BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            boxShadow: <BoxShadow>[BoxShadow(color: Color(0x1F0F1F2A), offset: Offset(0, -8), blurRadius: 24)],
          ),
          child: Material(type: MaterialType.transparency, child: body),
        ),
      ),
    );
  }
}

/// Painel que entra deslizando e some na hora ao fechar (filtros e mensagem).
class AnimatedSheet extends StatefulWidget {
  const AnimatedSheet({super.key, required this.onDismiss, required this.child});
  final VoidCallback onDismiss;
  final Widget child;

  @override
  State<AnimatedSheet> createState() => _AnimatedSheetState();
}

class _AnimatedSheetState extends State<AnimatedSheet> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 300))
    ..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SheetOverlay(animation: _controller, onDismiss: widget.onDismiss, child: widget.child);
  }
}

/// Abre um painel de baixo fora do catálogo (usado no seletor de área).
Future<T?> showReparaSheet<T>(BuildContext context, WidgetBuilder builder) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Fechar',
    barrierColor: AppColors.overlay,
    transitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (dialogContext, animation, secondaryAnimation) => Align(
      alignment: Alignment.bottomCenter,
      child: builder(dialogContext),
    ),
    transitionBuilder: (dialogContext, animation, secondaryAnimation, child) {
      final slide = Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero)
          .animate(CurvedAnimation(parent: animation, curve: Curves.easeOut));
      return SlideTransition(position: slide, child: child);
    },
  );
}

/// Seletor "Área de atuação" (AreaSelect.tsx): um botão que abre a lista num painel.
class AreaSelect extends StatelessWidget {
  const AreaSelect({
    super.key,
    required this.value,
    required this.onChanged,
    this.onClosed,
    this.invalid = false,
    this.placeholder = 'Selecione sua área',
  });

  final String value;
  final ValueChanged<String> onChanged;
  final VoidCallback? onClosed;
  final bool invalid;
  final String placeholder;

  Future<void> _open(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final picked = await showReparaSheet<String>(context, (sheetContext) => _AreaSheet(value: value));
    if (picked != null) onChanged(picked);
    onClosed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final empty = value.isEmpty;
    return Pressable(
      onTap: () => _open(context),
      semanticsLabel: 'Área de atuação',
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: invalid ? AppColors.error : AppColors.border),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                empty ? placeholder : value,
                style: ts(16, color: empty ? const Color(0xFF7B8D97) : AppColors.ink, lineHeight: 24),
              ),
            ),
            const SizedBox(width: 8),
            Transform.rotate(
              angle: math.pi / 2,
              child: const AppIcon('chevron', size: 18, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _AreaSheet extends StatelessWidget {
  const _AreaSheet({required this.value});
  final String value;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: 480, maxHeight: media.size.height * 0.7),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.only(top: 10),
        decoration: const BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: <BoxShadow>[BoxShadow(color: Color(0x1F0F1F2A), offset: Offset(0, -8), blurRadius: 24)],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 5),
                  decoration: BoxDecoration(color: const Color(0xFFC6D2D8), borderRadius: BorderRadius.circular(5)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 5, 16, 6),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child:
                          Text('Área de atuação', style: ts(20, weight: FontWeight.w600, lineHeight: 24, letterSpacing: -0.35)),
                    ),
                    RoundIconButton(
                      semanticsLabel: 'Fechar',
                      onTap: () => Navigator.of(context).pop(),
                      icon: const AppIcon('x', size: 20, color: AppColors.brand),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: EdgeInsets.fromLTRB(16, 4, 16, 16 + media.padding.bottom),
                  children: <Widget>[
                    for (final item in kAreaNames)
                      Pressable(
                        onTap: () => Navigator.of(context).pop(item),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 48),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: item == value ? AppColors.soft : AppColors.transparent,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  item,
                                  style: ts(16,
                                      weight: item == value ? FontWeight.w600 : FontWeight.w400,
                                      color: item == value ? AppColors.brand : AppColors.ink),
                                ),
                              ),
                              if (item == value) const AppIcon('check', size: 20, color: AppColors.brand),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Janela "Deseja sair da sua conta?".
Future<bool> confirmExitDialog(BuildContext context) async {
  final result = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Cancelar',
    barrierColor: const Color(0x660F1F2A),
    transitionDuration: const Duration(milliseconds: 150),
    pageBuilder: (dialogContext, animation, secondaryAnimation) => Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 384),
          child: Material(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text('Deseja sair da sua conta?', style: ts(16, weight: FontWeight.w600, lineHeight: 24)),
                  const SizedBox(height: 20),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: AppButton(
                          kind: ButtonKind.secondary,
                          minHeight: 48,
                          fontSize: 16,
                          padding: EdgeInsets.zero,
                          onPressed: () => Navigator.of(dialogContext).pop(false),
                          children: const <Widget>[Text('Cancelar')],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: AppButton(
                          minHeight: 48,
                          fontSize: 16,
                          padding: EdgeInsets.zero,
                          onPressed: () => Navigator.of(dialogContext).pop(true),
                          children: const <Widget>[Text('Sair')],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
    transitionBuilder: (dialogContext, animation, secondaryAnimation, child) => FadeTransition(opacity: animation, child: child),
  );
  return result ?? false;
}
