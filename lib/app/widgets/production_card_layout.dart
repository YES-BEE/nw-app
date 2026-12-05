import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

/// Shared surface height, based on the existing style card's text and sections.
abstract final class ProductionCardLayout {
  static const lotSectionSpacing = 16.0;

  static double height(BuildContext context, double width) {
    final text = Theme.of(context).textTheme;
    final scaler = MediaQuery.textScalerOf(context);
    final title = text.titleMedium!.copyWith(height: 1.25);
    final description = text.bodySmall!.copyWith(height: 1.35);
    final status = text.labelSmall!.copyWith(height: 1.3);
    double line(TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: 'Ag', style: style),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final height = painter.height;
      painter.dispose();
      return height;
    }

    final titleHeight = math.max(
      scaler.scale(title.fontSize!) * 1.25,
      scaler.scale(status.fontSize!) * 1.3 + 8,
    );
    final header = math.max(
      44.0,
      titleHeight + 6 + scaler.scale(description.fontSize!) * 1.35 * 3,
    );
    final metrics = math.max(
      22.0,
      line(text.titleMedium!.copyWith(fontSize: 18, height: 1.25)) +
          line(description),
    );
    final button = math.max(48.0, math.max(22.0, line(text.labelLarge!)) + 20);
    final stacked = width - 24 < 280 || scaler.scale(14) > 18;
    // Keep both card types equally tall while giving the three lot section
    // gaps room to grow beyond the original 10 dp spacing.
    return (lotSectionSpacing - 10) * 3 +
        24 +
        header +
        10 +
        metrics +
        12 +
        button +
        (stacked ? math.max(5.0, line(status)) + 16 : 0);
  }
}
