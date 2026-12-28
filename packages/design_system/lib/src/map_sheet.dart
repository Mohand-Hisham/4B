import 'dart:math';

import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'page.dart';
import 'tokens.dart';

/// A map with a sheet over its lower part, which scrolls when it gets too tall.
///
/// The map ends just below the sheet's top edge, so its middle stays visible.
class MapSheetView extends StatelessWidget {
  const MapSheetView({
    required this.map,
    required this.children,
    this.pin,
    this.attribution,
    this.action,
    this.onBack,
    this.backTooltip,
    super.key,
  }) : assert((onBack == null) == (backTooltip == null));

  final Widget map;

  /// The content of the sheet.
  final List<Widget> children;

  /// Stays in the middle of the map while the map moves.
  final Widget? pin;

  /// Names the sources of the map, at its lower edge.
  final Widget? attribution;

  /// A [MapButton] at the lower edge of the map.
  final Widget? action;
  final VoidCallback? onBack;
  final String? backTooltip;

  @override
  Widget build(BuildContext context) {
    final colors = FourBColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // There is no app bar to pick status icons that show on the map.
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
          .copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        body: CustomMultiChildLayout(
          delegate: _MapSheetLayout(),
          children: [
            LayoutId(
              id: _Part.map,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  map,
                  if (pin case final pin?)
                    IgnorePointer(
                      child: ExcludeSemantics(child: Center(child: pin)),
                    ),
                ],
              ),
            ),
            LayoutId(
              id: _Part.top,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: FourBSpacing.screenEdge,
                    vertical: FourBSpacing.s8,
                  ),
                  child: Align(
                    alignment: AlignmentDirectional.topStart,
                    heightFactor: 1,
                    child: onBack == null
                        ? null
                        : MapButton(
                            icon: LucideIcons.arrowLeft,
                            tooltip: backTooltip!,
                            onPressed: onBack,
                            directional: true,
                          ),
                  ),
                ),
              ),
            ),
            LayoutId(
              id: _Part.bottom,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  FourBSpacing.screenEdge,
                  0,
                  FourBSpacing.screenEdge,
                  FourBSpacing.s16,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: FourBSpacing.s8,
                  children: [
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.bottomStart,
                        heightFactor: 1,
                        child: attribution,
                      ),
                    ),
                    ?action,
                  ],
                ),
              ),
            ),
            LayoutId(
              id: _Part.sheet,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surfaceSheet,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(FourBRadius.xl),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: colors.sheetShadow,
                      offset: const Offset(0, -4),
                      blurRadius: 20,
                    ),
                  ],
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: FourBSpacing.s12),
                      // Only a picture of a handle, as in the frames.
                      Container(
                        width: 40,
                        height: 4,
                        decoration: ShapeDecoration(
                          color: colors.borderStrong,
                          shape: const StadiumBorder(),
                        ),
                      ),
                      Flexible(
                        child: SingleChildScrollView(
                          padding: EdgeInsets.symmetric(
                            horizontal: max(
                              FourBSpacing.screenEdge,
                              (MediaQuery.widthOf(context) - 480) / 2,
                            ),
                            vertical: FourBSpacing.s16,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: children,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _Part { map, top, bottom, sheet }

class _MapSheetLayout extends MultiChildLayoutDelegate {
  @override
  void performLayout(Size size) {
    final width = BoxConstraints(minWidth: size.width, maxWidth: size.width);
    final top = layoutChild(_Part.top, width);
    final bottom = layoutChild(_Part.bottom, width);
    final sheet = layoutChild(
      _Part.sheet,
      width.copyWith(
        // The sheet scrolls, so the buttons and the credits always fit above it.
        // On a very low screen it still gets some room.
        maxHeight: max(
          size.height * 0.4,
          min(size.height * 0.75, size.height - top.height - bottom.height),
        ),
      ),
    );
    final edge = size.height - sheet.height;
    layoutChild(
      _Part.map,
      BoxConstraints.tightFor(
        width: size.width,
        height: min(size.height, edge + FourBRadius.xl),
      ),
    );
    positionChild(_Part.map, Offset.zero);
    positionChild(_Part.top, Offset.zero);
    positionChild(_Part.bottom, Offset(0, edge - bottom.height));
    positionChild(_Part.sheet, Offset(0, edge));
  }

  @override
  bool shouldRelayout(_MapSheetLayout old) => false;
}

/// A round button that floats over the map.
class MapButton extends StatelessWidget {
  const MapButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.directional = false,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  /// For icons that point along the reading direction.
  final bool directional;

  @override
  Widget build(BuildContext context) {
    final colors = FourBColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: colors.cardShadow,
            offset: const Offset(0, 2),
            blurRadius: 8,
          ),
        ],
      ),
      child: IconButton(
        onPressed: onPressed,
        tooltip: tooltip,
        style: IconButton.styleFrom(
          fixedSize: const Size.square(minTapTarget),
          shape: const CircleBorder(),
          backgroundColor: colors.surfaceSheet,
          foregroundColor: colors.textPrimary,
        ),
        icon: directional ? DirectionalIcon(icon) : Icon(icon),
      ),
    );
  }
}
