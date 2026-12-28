import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// A text field with its label above, and a hint or an error below.
class FourBTextField extends StatelessWidget {
  const FourBTextField({
    required this.label,
    required this.controller,
    this.helper,
    this.error,
    this.hint,
    this.prefix,
    this.icon,
    this.iconColor,
    this.focusNode,
    this.autofocus = false,
    this.alwaysLeftToRight = false,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.autofillHints,
    this.inputFormatters,
    this.onChanged,
    this.onSubmitted,
    super.key,
  });

  final String label;
  final TextEditingController controller;
  final String? helper;
  final String? error;
  final String? hint;

  /// Fixed text at the start of the field, such as a country code.
  final String? prefix;

  /// An icon at the start of the field, when there is no [prefix].
  final IconData? icon;

  /// `textPrimary` when null.
  final Color? iconColor;
  final FocusNode? focusNode;
  final bool autofocus;

  /// For phone numbers, which read left to right in Arabic too.
  final bool alwaysLeftToRight;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final colors = FourBColors.of(context);
    final text = Theme.of(context).textTheme;
    OutlineInputBorder border(BorderSide side) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(FourBRadius.md),
      borderSide: side,
    );
    final message = error ?? helper;

    final field = TextField(
      controller: controller,
      focusNode: focusNode,
      autofocus: autofocus,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      textCapitalization: textCapitalization,
      autofillHints: autofillHints,
      inputFormatters: inputFormatters,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      style: text.bodyLarge,
      cursorColor: colors.borderFocus,
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: colors.surfaceField,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: FourBSpacing.s16,
          vertical: 14,
        ),
        hintText: hint,
        hintStyle: text.bodyLarge?.copyWith(color: colors.textPlaceholder),
        prefixIconConstraints: const BoxConstraints(),
        prefixIcon: switch (prefix) {
          null when icon != null => Padding(
            padding: const EdgeInsetsDirectional.only(
              start: FourBSpacing.s16,
              // The field adds 4 more after an icon.
              end: FourBSpacing.s8,
            ),
            child: Icon(icon, size: 20, color: iconColor ?? colors.textPrimary),
          ),
          null => null,
          final prefix => Padding(
            padding: const EdgeInsetsDirectional.only(start: FourBSpacing.s16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(prefix, style: text.bodyLarge),
                Container(
                  width: 1,
                  height: 20,
                  margin: const EdgeInsetsDirectional.only(
                    start: FourBSpacing.s12,
                    // The field adds 4 more after a prefix.
                    end: FourBSpacing.s8,
                  ),
                  color: colors.borderStrong,
                ),
              ],
            ),
          ),
        },
        enabledBorder: border(
          error == null
              ? BorderSide.none
              : BorderSide(color: colors.danger, width: 1.5),
        ),
        focusedBorder: border(
          BorderSide(
            color: error == null ? colors.borderFocus : colors.danger,
            width: 2,
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // One node, so a screen reader names the field.
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(label, style: text.labelMedium),
              const SizedBox(height: FourBSpacing.s8),
              if (alwaysLeftToRight)
                Directionality(textDirection: TextDirection.ltr, child: field)
              else
                field,
            ],
          ),
        ),
        if (message != null) ...[
          const SizedBox(height: FourBSpacing.s8),
          FieldMessage(message, isError: error != null),
        ],
      ],
    );
  }
}

/// The small line under a field. Errors are read aloud when they appear.
class FieldMessage extends StatelessWidget {
  const FieldMessage(this.message, {this.isError = false, super.key});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final colors = FourBColors.of(context);
    return Semantics(
      liveRegion: isError,
      child: Text(
        message,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: isError ? colors.danger : colors.textSecondary),
      ),
    );
  }
}

/// A code shown as one box for each digit.
///
/// Underneath is a single text field, so pasting, autofill and screen readers
/// treat it as one value.
class CodeField extends StatefulWidget {
  const CodeField({
    required this.label,
    required this.controller,
    required this.toWesternDigits,
    this.length = 6,
    this.hasError = false,
    this.onChanged,
    this.onSubmitted,
    super.key,
  });

  final String label;
  final TextEditingController controller;

  /// Turns digits typed on an Arabic keyboard into 0-9.
  final String Function(String) toWesternDigits;
  final int length;
  final bool hasError;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  State<CodeField> createState() => _CodeFieldState();
}

class _CodeFieldState extends State<CodeField> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  TextEditingValue _keepDigits(TextEditingValue _, TextEditingValue value) {
    final digits = widget
        .toWesternDigits(value.text)
        .replaceAll(RegExp('[^0-9]'), '');
    final text = digits.substring(0, min(digits.length, widget.length));
    // The boxes have no cursor, so typing always continues at the end.
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = FourBColors.of(context);
    final style = Theme.of(context).textTheme.titleMedium!;
    final height = max(
      56.0,
      MediaQuery.textScalerOf(context).scale(28) + FourBSpacing.s16,
    );
    final gap = MediaQuery.widthOf(context) < 390
        ? FourBSpacing.s8
        : FourBSpacing.s12;

    Widget box(int index, String text) {
      final active = _focus.hasFocus && index == text.length;
      return Flexible(
        child: Container(
          constraints: BoxConstraints(maxWidth: 48, minHeight: height),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors.surfaceField,
            borderRadius: BorderRadius.circular(FourBRadius.md),
            border: widget.hasError
                ? Border.all(color: colors.danger, width: 1.5)
                : active
                ? Border.all(color: colors.borderFocus, width: 2)
                : null,
          ),
          child: Text(index < text.length ? text[index] : '', style: style),
        ),
      );
    }

    // Digits read left to right in Arabic too.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox(
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ExcludeSemantics(
              child: ListenableBuilder(
                listenable: Listenable.merge([widget.controller, _focus]),
                builder: (context, _) => Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: gap,
                  children: [
                    for (var i = 0; i < widget.length; i++)
                      box(i, widget.controller.text),
                  ],
                ),
              ),
            ),
            Semantics(
              label: widget.label,
              child: TextField(
                controller: widget.controller,
                focusNode: _focus,
                autofocus: true,
                expands: true,
                maxLines: null,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.oneTimeCode],
                enableSuggestions: false,
                autocorrect: false,
                showCursor: false,
                style: style.copyWith(color: Colors.transparent),
                inputFormatters: [TextInputFormatter.withFunction(_keepDigits)],
                onTap: () =>
                    widget.controller.selection = TextSelection.collapsed(
                      offset: widget.controller.text.length,
                    ),
                onChanged: widget.onChanged,
                onSubmitted: widget.onSubmitted,
                decoration: const InputDecoration.collapsed(hintText: ''),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
