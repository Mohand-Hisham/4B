import 'dart:math';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Fills the screen, and scrolls when the content is taller. A [Spacer] in
/// [children] pushes what follows it to the bottom.
class FillScrollView extends StatelessWidget {
  const FillScrollView({
    required this.children,
    this.crossAxisAlignment = CrossAxisAlignment.stretch,
    super.key,
  });

  final List<Widget> children;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) {
    // Keeps lines readable on tablets.
    final side = max(
      FourBSpacing.screenEdge,
      (MediaQuery.widthOf(context) - 480) / 2,
    );
    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: EdgeInsets.symmetric(
              horizontal: side,
              vertical: FourBSpacing.s12,
            ),
            sliver: SliverFillRemaining(
              hasScrollBody: false,
              child: Column(
                crossAxisAlignment: crossAxisAlignment,
                children: children,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A screen with a centred title, and a round back button when [onBack] is set.
class FourBPage extends StatelessWidget {
  const FourBPage({
    required this.title,
    required this.children,
    this.onBack,
    this.backTooltip,
    super.key,
  }) : assert((onBack == null) == (backTooltip == null));

  final String title;
  final List<Widget> children;
  final VoidCallback? onBack;
  final String? backTooltip;

  @override
  Widget build(BuildContext context) {
    final colors = FourBColors.of(context);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leadingWidth: FourBSpacing.screenEdge + minTapTarget,
        leading: onBack == null
            ? null
            : Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: FourBSpacing.screenEdge,
                ),
                child: Center(
                  child: IconButton(
                    onPressed: onBack,
                    tooltip: backTooltip,
                    style: IconButton.styleFrom(
                      fixedSize: const Size.square(minTapTarget),
                      shape: const CircleBorder(),
                      side: BorderSide(color: colors.borderSubtle),
                      foregroundColor: colors.textPrimary,
                    ),
                    icon: const DirectionalIcon(LucideIcons.arrowLeft),
                  ),
                ),
              ),
        title: Text(title),
      ),
      body: FillScrollView(children: children),
    );
  }
}

/// An icon that points along the reading direction, so it flips in Arabic.
class DirectionalIcon extends StatelessWidget {
  const DirectionalIcon(this.icon, {this.size, this.color, super.key});

  final IconData icon;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) => Transform.flip(
    flipX: Directionality.of(context) == TextDirection.rtl,
    child: Icon(icon, size: size, color: color),
  );
}
