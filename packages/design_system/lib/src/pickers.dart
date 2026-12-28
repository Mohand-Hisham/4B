import 'dart:math';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'fields.dart';
import 'tokens.dart';

/// Looks like a text field, but opens a list or a calendar.
class PickerField extends StatelessWidget {
  const PickerField({
    required this.icon,
    required this.placeholder,
    required this.onTap,
    this.label,
    this.value,
    this.helper,
    this.error,
    super.key,
  });

  final String? label;
  final IconData icon;
  final String placeholder;
  final String? value;
  final String? helper;
  final String? error;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = FourBColors.of(context);
    final text = Theme.of(context).textTheme;
    final message = error ?? helper;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: Semantics(
            button: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (label case final label?) ...[
                  Text(label, style: text.labelMedium),
                  const SizedBox(height: FourBSpacing.s8),
                ],
                Material(
                  color: colors.surfaceField,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(FourBRadius.md),
                    side: error == null
                        ? BorderSide.none
                        : BorderSide(color: colors.danger, width: 1.5),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: onTap,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: controlHeight,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: FourBSpacing.s16,
                          vertical: 14,
                        ),
                        child: Row(
                          spacing: FourBSpacing.s12,
                          children: [
                            Icon(
                              icon,
                              size: 20,
                              // The search field on home has no label.
                              color: label == null
                                  ? colors.textPrimary
                                  : colors.textSecondary,
                            ),
                            Expanded(
                              child: Text(
                                value ?? placeholder,
                                style: text.bodyLarge?.copyWith(
                                  color: value == null
                                      ? colors.textPlaceholder
                                      : null,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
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

/// A box to add a photo to. Its border turns green once there is one.
class PhotoBox extends StatelessWidget {
  const PhotoBox({
    required this.title,
    required this.hint,
    required this.added,
    required this.onTap,
    super.key,
  });

  final String title;
  final String hint;
  final bool added;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = FourBColors.of(context);
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: CustomPaint(
          foregroundPainter: _BoxBorder(
            color: added ? colors.success : colors.borderStrong,
            dashed: !added,
          ),
          child: Material(
            color: colors.surfaceField,
            borderRadius: BorderRadius.circular(FourBRadius.lg),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(FourBSpacing.s20),
                child: Column(
                  children: [
                    Icon(
                      added ? LucideIcons.circleCheck : LucideIcons.camera,
                      size: 24,
                      color: added ? colors.success : colors.textPrimary,
                    ),
                    const SizedBox(height: FourBSpacing.s12),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: text.labelLarge,
                    ),
                    const SizedBox(height: FourBSpacing.s4),
                    Text(
                      hint,
                      textAlign: TextAlign.center,
                      style: text.bodyMedium?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BoxBorder extends CustomPainter {
  const _BoxBorder({required this.color, required this.dashed});

  final Color color;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final width = dashed ? 1.0 : 1.5;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(width / 2),
          const Radius.circular(FourBRadius.lg),
        ),
      );
    if (!dashed) {
      canvas.drawPath(path, paint);
      return;
    }
    const dash = 4.0;
    const gap = 3.0;
    for (final line in path.computeMetrics()) {
      for (var at = 0.0; at < line.length; at += dash + gap) {
        canvas.drawPath(
          line.extractPath(at, min(at + dash, line.length)),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_BoxBorder old) =>
      old.color != color || old.dashed != dashed;
}
