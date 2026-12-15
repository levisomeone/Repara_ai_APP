import '../../widgets/tema_escuro.dart';
import 'package:flutter/material.dart';

import '../../data/account_store.dart';
import '../../data/models.dart';
import '../../data/text_utils.dart';
import '../../theme.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common.dart';

/// Foto redonda do profissional (.avatar). Usa a imagem profissionais.png
/// (3 colunas × 2 linhas) e, sem ela, mostra as iniciais.
class ProAvatar extends StatelessWidget {
  const ProAvatar({super.key, required this.pro, this.size = 72, this.borderWidth = 0, this.fontSize = 25});

  final Pro pro;
  final double size;
  final double borderWidth;
  final double fontSize;

  Widget _initials() => Center(
        child: Text(
          initialsOf(pro.name, upper: false),
          style: ts(fontSize, weight: FontWeight.w600, color: AppColors.brand),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final inner = size - borderWidth * 2;
    Widget content;
    if (pro.photoUrl != null && pro.photoUrl!.isNotEmpty) {
      content = Fotografia(child: Image.network(
        pro.photoUrl!,
        width: inner,
        height: inner,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stack) => _initials(),
      ));
    } else if (pro.photoIndex != null && AppAssets.spriteAvailable) {
      final index = pro.photoIndex!;
      final column = index % 3;
      final row = index < 3 ? 0 : 1;
      content = SizedBox(
        width: inner,
        height: inner,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: <Widget>[
            Positioned(
              left: -column * inner,
              top: -row * inner,
              width: inner * 3,
              height: inner * 2,
              child: Fotografia(child: Image.asset(
                AppAssets.sprite,
                fit: BoxFit.fill,
                errorBuilder: (context, error, stack) => const SizedBox.shrink(),
              )),
            ),
          ],
        ),
      );
    } else {
      content = _initials();
    }
    return Semantics(
      label: 'Foto de ${pro.name}',
      image: true,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.soft,
          border: borderWidth > 0 ? Border.all(color: AppColors.white, width: borderWidth) : null,
        ),
        child: ClipOval(child: content),
      ),
    );
  }
}

/// Selo azul de "Perfil verificado" (.verified).
class VerifiedBadge extends StatelessWidget {
  const VerifiedBadge({super.key, this.size = 13, this.borderWidth = 1.5, this.iconSize = 10});
  final double size;
  final double borderWidth;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.brand,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.white, width: borderWidth),
      ),
      alignment: Alignment.center,
      child: AppIcon('check', size: iconSize, color: AppColors.white),
    );
  }
}

/// Etiqueta amarela com a área (.area-tag).
class AreaTag extends StatelessWidget {
  const AreaTag(this.area, {super.key, this.withBorder = false});
  final String area;
  final bool withBorder;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 140),
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: AppColors.amber,
        borderRadius: BorderRadius.circular(999),
        border: withBorder ? Border.all(color: AppColors.white, width: 2) : null,
      ),
      child: Text(
        area,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: ts(11, weight: FontWeight.w600, lineHeight: withBorder ? 20 : 22),
      ),
    );
  }
}

/// Coração de salvar nos favoritos, com o "pulinho" ao salvar.
class FavoriteButton extends StatefulWidget {
  const FavoriteButton({super.key, required this.saved, required this.onTap, this.label});
  final bool saved;
  final VoidCallback onTap;
  final String? label;

  @override
  State<FavoriteButton> createState() => _FavoriteButtonState();
}

class _FavoriteButtonState extends State<FavoriteButton> with SingleTickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 250));
  late final Animation<double> _scale = TweenSequence<double>(<TweenSequenceItem<double>>[
    TweenSequenceItem<double>(tween: Tween<double>(begin: 1, end: 1.25), weight: 50),
    TweenSequenceItem<double>(tween: Tween<double>(begin: 1.25, end: 1), weight: 50),
  ]).animate(_pop);

  @override
  void didUpdateWidget(FavoriteButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.saved && widget.saved) _pop.forward(from: 0);
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: widget.onTap,
      semanticsLabel: widget.label,
      child: SizedBox(
        width: 40,
        height: 40,
        child: Center(
          child: ScaleTransition(
            scale: _scale,
            child: AppIcon(
              'heart',
              size: 19,
              filled: widget.saved,
              color: widget.saved ? AppColors.brand : const Color(0xFF7B8D97),
            ),
          ),
        ),
      ),
    );
  }
}

/// Card do profissional (.pro-card), normal ou compacto (.compact).
class ProCard extends StatelessWidget {
  const ProCard({
    super.key,
    required this.pro,
    required this.saved,
    required this.onOpen,
    required this.onFavorite,
    this.compact = false,
    this.highlighted = false,
  });

  final Pro pro;
  final bool saved;
  final VoidCallback onOpen;
  final VoidCallback onFavorite;
  final bool compact;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final avatarSize = compact ? 56.0 : 72.0;
    return Pressable(
      onTap: onOpen,
      semanticsLabel: 'Ver perfil de ${pro.name}',
      builder: (context, pressed) => Container(
        decoration: BoxDecoration(
          color: pressed ? AppColors.subtle : AppColors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: highlighted ? AppColors.brand : AppColors.border),
          boxShadow: const <BoxShadow>[
            BoxShadow(color: Color(0x030F1F2A), offset: Offset(0, 1), blurRadius: 2),
            BoxShadow(color: Color(0x030F1F2A), offset: Offset(0, 4), blurRadius: 12),
          ],
        ),
        child: Stack(
          children: <Widget>[
            Padding(
              padding: EdgeInsets.fromLTRB(11, compact ? 15 : 16, 11, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SizedBox(
                    height: avatarSize + 12,
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.topCenter,
                      children: <Widget>[
                        ProAvatar(pro: pro, size: avatarSize),
                        Positioned(bottom: 0, child: AreaTag(pro.area, withBorder: true)),
                      ],
                    ),
                  ),
                  SizedBox(height: compact ? 9 : 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          pro.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ts(compact ? 13 : 15, weight: FontWeight.w600, lineHeight: 21, letterSpacing: -0.2),
                        ),
                      ),
                      if (pro.verified) ...<Widget>[const SizedBox(width: 4), const VerifiedBadge()],
                    ],
                  ),
                  Text(
                    pro.job,
                    textAlign: TextAlign.center,
                    style: ts(compact ? 12 : 13, color: AppColors.secondary, lineHeight: 20),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      const AppIcon('pin', size: 12, color: AppColors.muted),
                      const SizedBox(width: 3),
                      Flexible(
                        child: Text(
                          <String>[pro.district, if (pro.distance != null) formatDistancia(pro.distance)!].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          softWrap: false,
                          style: ts(11, color: AppColors.muted, lineHeight: 18),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Pressable(
                    onTap: onOpen,
                    child: Container(
                      height: compact ? 32 : 36,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.brand, width: 1.5),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Text('Ver perfil', style: ts(compact ? 12 : 13, weight: FontWeight.w600, color: AppColors.brand)),
                          const SizedBox(width: 10),
                          const AppIcon('chevron', size: 15, color: AppColors.brand),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              right: 2,
              top: 3,
              child: FavoriteButton(
                saved: saved,
                onTap: onFavorite,
                label: '${saved ? 'Remover' : 'Salvar'} ${pro.name} nos favoritos',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
