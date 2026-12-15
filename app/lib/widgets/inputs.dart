import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/text_utils.dart';
import '../theme.dart';

/// Moldura de campo que muda a borda e mostra o "anel" quando o campo está em foco
/// (.campo-controle, inputs da tela de login, .search-box e .campo-local).
class FieldShell extends StatefulWidget {
  const FieldShell({
    super.key,
    required this.focusNode,
    required this.child,
    this.radius = 12,
    this.minHeight = 48,
    this.height,
    this.invalid = false,
    this.readOnly = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    this.focusBorderWidth = 1,
    this.ringWidth = 3,
    this.ringColor = const Color(0x330F5F73),
    this.borderColor = AppColors.border,
    this.background = AppColors.white,
    this.shadow,
    this.focusBorderColor = AppColors.brand,
    this.borderRadius,
  });

  final FocusNode focusNode;
  final Widget child;
  final double radius;
  final double minHeight;
  final double? height;
  final bool invalid;
  final bool readOnly;
  final EdgeInsets padding;
  final double focusBorderWidth;
  final double ringWidth;
  final Color ringColor;
  final Color borderColor;
  final Color background;
  final List<BoxShadow>? shadow;
  final Color focusBorderColor;

  /// Cantos diferentes em cada ponta (ex.: balão de mensagem). Se nulo, usa [radius].
  final BorderRadius? borderRadius;

  @override
  State<FieldShell> createState() => _FieldShellState();
}

class _FieldShellState extends State<FieldShell> {
  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_changed);
  }

  @override
  void didUpdateWidget(FieldShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_changed);
      widget.focusNode.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final focused = widget.focusNode.hasFocus && !widget.readOnly;
    final borderWidth = focused ? widget.focusBorderWidth : 1.0;
    final extra = borderWidth - 1;
    Color borderColor = widget.borderColor;
    if (focused) borderColor = widget.focusBorderColor;
    if (widget.invalid) borderColor = AppColors.error;
    return Container(
      height: widget.height,
      constraints: BoxConstraints(minHeight: widget.height ?? widget.minHeight),
      padding: EdgeInsets.fromLTRB(
        math.max(0.0, widget.padding.left - extra),
        math.max(0.0, widget.padding.top - extra),
        math.max(0.0, widget.padding.right - extra),
        math.max(0.0, widget.padding.bottom - extra),
      ),
      decoration: BoxDecoration(
        color: widget.readOnly ? AppColors.subtle : widget.background,
        borderRadius: widget.borderRadius ?? BorderRadius.circular(widget.radius),
        border: Border.all(color: borderColor, width: borderWidth),
        boxShadow: focused && widget.ringWidth > 0
            ? <BoxShadow>[BoxShadow(color: widget.ringColor, spreadRadius: widget.ringWidth)]
            : widget.shadow,
      ),
      alignment: Alignment.centerLeft,
      child: widget.child,
    );
  }
}

/// Decoração "sem borda" para os TextField dentro de uma [FieldShell].
InputDecoration bareInput({String? hint, double fontSize = 16, Color hintColor = AppColors.placeholder}) {
  return InputDecoration(
    isCollapsed: true,
    isDense: true,
    border: InputBorder.none,
    enabledBorder: InputBorder.none,
    focusedBorder: InputBorder.none,
    contentPadding: EdgeInsets.zero,
    hintText: hint,
    hintStyle: ts(fontSize, color: hintColor),
    counterText: '',
  );
}

/// Máscara de CPF/CNPJ enquanto digita (formatCpfCnpj do Make).
class CpfCnpjFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = formatCpfCnpj(newValue.text);
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}

/// Troca quebras de linha por espaço (campo de endereço).
final TextInputFormatter noNewLines = FilteringTextInputFormatter.deny(RegExp(r'\n'), replacementString: ' ');

/// Rótulo dos campos do perfil (.campo-rotulo).
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key, this.suffix});
  final String text;
  final String? suffix;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        text: text,
        style: ts(14, weight: FontWeight.w600, lineHeight: 20),
        children: <InlineSpan>[
          if (suffix != null)
            TextSpan(text: ' $suffix', style: ts(14, weight: FontWeight.w400, color: AppColors.muted, lineHeight: 20)),
        ],
      ),
    );
  }
}

/// Campo de texto padrão do perfil (.campo-controle).
class ControlField extends StatelessWidget {
  const ControlField({
    super.key,
    required this.controller,
    required this.focusNode,
    this.hint,
    this.invalid = false,
    this.readOnly = false,
    this.minLines = 1,
    this.maxLines = 1,
    this.maxLength,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
    this.onChanged,
    this.minHeight = 48,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String? hint;
  final bool invalid;
  final bool readOnly;
  final int minLines;
  final int maxLines;
  final int? maxLength;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    return FieldShell(
      focusNode: focusNode,
      invalid: invalid,
      readOnly: readOnly,
      minHeight: minHeight,
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        readOnly: readOnly,
        minLines: minLines,
        maxLines: maxLines,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        textCapitalization: textCapitalization,
        inputFormatters: <TextInputFormatter>[
          if (maxLength != null) LengthLimitingTextInputFormatter(maxLength),
          ...?inputFormatters,
        ],
        onChanged: onChanged,
        cursorColor: AppColors.brand,
        style: ts(16, color: readOnly ? AppColors.secondary : AppColors.ink, lineHeight: 24),
        decoration: bareInput(hint: hint),
      ),
    );
  }
}
