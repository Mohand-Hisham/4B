import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

enum VehiclePicture { economy, comfort, motorbike }

/// One ride to choose: a picture, a name and the price.
class VehicleOption extends StatelessWidget {
  const VehicleOption({
    required this.picture,
    required this.title,
    required this.subtitle,
    required this.price,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final VehiclePicture picture;
  final String title;
  final String subtitle;
  final String price;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = FourBColors.of(context);
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: selected,
        child: Material(
          color: selected ? colors.surfaceSelected : colors.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(FourBRadius.lg),
            side: selected
                ? BorderSide(color: colors.borderFocus, width: 2)
                : BorderSide(color: colors.borderSubtle),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 76),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: FourBSpacing.s16,
                  vertical: FourBSpacing.s12,
                ),
                child: Row(
                  spacing: FourBSpacing.s12,
                  children: [
                    CustomPaint(
                      size: const Size(80, 40),
                      painter: _VehiclePainter(picture, colors),
                    ),
                    Expanded(
                      // The price moves below the name when there is no room.
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: FourBSpacing.s12,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(title, style: text.titleSmall),
                              Text(
                                subtitle,
                                style: text.bodyMedium?.copyWith(
                                  color: colors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          Text(price, style: text.titleSmall),
                        ],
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

/// Traced from docs/design/03-prices.png. Vehicles face the same way in Arabic.
class _VehiclePainter extends CustomPainter {
  const _VehiclePainter(this.picture, this.colors);

  final VehiclePicture picture;
  final FourBColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final body = Paint()..color = colors.brandDefault;
    final dark = Paint()..color = colors.textPrimary;
    final gap = Paint()..color = colors.surfaceCard;
    void wheel(Offset center) => canvas
      ..drawCircle(center, 7, dark)
      ..drawCircle(center, 2.7, gap);

    switch (picture) {
      case VehiclePicture.economy:
        canvas
          ..drawPath(
            Path()
              ..moveTo(9.5, 32)
              ..quadraticBezierTo(7.5, 32, 7.5, 30)
              ..lineTo(7.5, 23)
              ..quadraticBezierTo(8, 18, 15.5, 17)
              ..lineTo(23.5, 7.2)
              ..quadraticBezierTo(26, 4, 30, 4)
              ..lineTo(55, 4)
              ..quadraticBezierTo(59.5, 4, 62, 7.5)
              ..lineTo(68, 17)
              ..quadraticBezierTo(72.5, 18.5, 72.5, 23)
              ..lineTo(72.5, 30)
              ..quadraticBezierTo(72.5, 32, 70.5, 32)
              ..close(),
            body,
          )
          ..drawPath(
            Path()
              ..moveTo(25.5, 16)
              ..lineTo(30.5, 9)
              ..quadraticBezierTo(31.2, 8, 32.5, 8)
              ..lineTo(40.6, 8)
              ..lineTo(40.6, 16)
              ..close(),
            gap,
          )
          ..drawPath(
            Path()
              ..moveTo(44.4, 16)
              ..lineTo(44.4, 8)
              ..lineTo(54.5, 8)
              ..quadraticBezierTo(56, 8, 56.8, 9.2)
              ..lineTo(61.5, 16)
              ..close(),
            gap,
          );
        wheel(const Offset(21.5, 32));
        wheel(const Offset(58.5, 32));
      case VehiclePicture.comfort:
        canvas
          ..drawPath(
            Path()
              ..moveTo(4, 32)
              ..quadraticBezierTo(2, 32, 2, 30)
              ..lineTo(2, 26)
              ..quadraticBezierTo(2, 20.5, 9, 19)
              ..lineTo(23, 17)
              ..lineTo(32.5, 8.2)
              ..quadraticBezierTo(35, 6, 38, 6)
              ..lineTo(52, 6)
              ..quadraticBezierTo(56.5, 6, 60, 9)
              ..lineTo(67, 16)
              ..lineTo(73.5, 18)
              ..quadraticBezierTo(78, 19.5, 78, 24)
              ..lineTo(78, 30)
              ..quadraticBezierTo(78, 32, 76, 32)
              ..close(),
            body,
          )
          ..drawPath(
            Path()
              ..moveTo(29, 17)
              ..lineTo(35.5, 11)
              ..quadraticBezierTo(36.7, 10, 38.3, 10)
              ..lineTo(44.1, 10)
              ..lineTo(44.1, 17)
              ..close(),
            gap,
          )
          ..drawPath(
            Path()
              ..moveTo(47.9, 17)
              ..lineTo(47.9, 10)
              ..lineTo(51.5, 10)
              ..quadraticBezierTo(54, 10, 55.8, 11.5)
              ..lineTo(62, 17)
              ..close(),
            gap,
          );
        wheel(const Offset(19, 32));
        wheel(const Offset(62, 32));
      case VehiclePicture.motorbike:
        final tyre = Paint()
          ..color = colors.borderStrong
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4;
        final frame = Paint()
          ..color = colors.textPrimary
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
        canvas
          ..drawCircle(const Offset(18, 29), 8, tyre)
          ..drawCircle(const Offset(62, 29), 8, tyre)
          ..drawPath(
            Path()
              ..moveTo(18, 29)
              ..lineTo(29, 6.8)
              ..lineTo(24, 5.7),
            frame,
          )
          ..drawLine(const Offset(48, 29), const Offset(62, 29), frame)
          ..drawPath(
            Path()
              ..moveTo(28.2, 14)
              ..quadraticBezierTo(32, 10, 37, 10)
              ..quadraticBezierTo(42, 10, 45, 15)
              ..lineTo(64, 12)
              ..quadraticBezierTo(67.2, 12, 67.2, 14.3)
              ..quadraticBezierTo(67.2, 16, 65.5, 16.8)
              ..lineTo(52, 21)
              ..lineTo(47, 32)
              ..lineTo(35, 32)
              ..lineTo(30.5, 23)
              ..close(),
            body,
          );
    }
  }

  @override
  bool shouldRepaint(_VehiclePainter old) =>
      old.picture != picture || old.colors != colors;
}
