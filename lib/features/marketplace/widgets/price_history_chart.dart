import 'package:flutter/material.dart';

import '../../../core/models/compare_model.dart';
import '../../../core/models/market_model.dart';
import '../../../core/models/order_model.dart' show orderDay;
import '../../../core/theme/theme.dart';
import '../screens/listing_detail_screen.dart' show FactRows;

/// How a listing's price has moved: a line through the recorded prices, with the first, the
/// latest, the lowest and the highest written out. Nothing is shown for fewer than two points.
class PriceHistoryChart extends StatelessWidget {
  /// Oldest first.
  final List<PricePoint> points;
  const PriceHistoryChart({super.key, required this.points});

  static String _money(PricePoint p) => '${p.currency} ${marketMoney(p.value.roundToDouble())}';

  @override
  Widget build(BuildContext context) {
    if (points.length < 2) return const SizedBox.shrink();
    final low = points.reduce((a, b) => b.value < a.value ? b : a);
    final high = points.reduce((a, b) => b.value > a.value ? b : a);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: 'Price history from ${_money(points.first)} to ${_money(points.last)}',
          child: SizedBox(
            height: 140,
            child: CustomPaint(
              key: const Key('price-history-chart'),
              painter: PriceHistoryPainter(values: [for (final p in points) p.value]),
            ),
          ),
        ),
        const SizedBox(height: 10),
        FactRows({
          'First (${orderDay(points.first.recordedAt)})': _money(points.first),
          'Latest (${orderDay(points.last.recordedAt)})': _money(points.last),
          'Lowest': _money(low),
          'Highest': _money(high),
        }),
      ],
    );
  }
}

/// Draws the values left to right, evenly spaced, between the lowest (bottom) and the highest
/// (top). The lowest and highest points are ringed.
class PriceHistoryPainter extends CustomPainter {
  final List<double> values;
  const PriceHistoryPainter({required this.values});

  static const _pad = 12.0;

  /// Where each value is drawn on a canvas of [size].
  List<Offset> offsets(Size size) {
    final low = values.reduce((a, b) => a < b ? a : b);
    final high = values.reduce((a, b) => a > b ? a : b);
    final span = high - low;
    final width = size.width - 2 * _pad, height = size.height - 2 * _pad;
    return [
      for (final (i, v) in values.indexed)
        Offset(
          _pad + width * i / (values.length - 1),
          // A price that never moved is a level line through the middle.
          span == 0 ? size.height / 2 : size.height - _pad - height * (v - low) / span,
        ),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final grid = Paint()
      ..color = AppTheme.borderColor
      ..strokeWidth = 1;
    for (var g = 0; g < 4; g++) {
      final y = _pad + (size.height - 2 * _pad) * g / 3;
      canvas.drawLine(Offset(_pad, y), Offset(size.width - _pad, y), grid);
    }
    final at = offsets(size);
    final line = Path()..moveTo(at.first.dx, at.first.dy);
    for (final p in at.skip(1)) {
      line.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = AppTheme.primaryColorDark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    final dot = Paint()..color = AppTheme.primaryColorDark;
    final lowAt = values.indexOf(values.reduce((a, b) => a < b ? a : b));
    final highAt = values.indexOf(values.reduce((a, b) => a > b ? a : b));
    for (final (i, p) in at.indexed) {
      if (lowAt != highAt && (i == lowAt || i == highAt)) {
        canvas.drawCircle(p, 6, Paint()..color = AppTheme.gold);
        canvas.drawCircle(p, 3.5, Paint()..color = AppTheme.surfaceColor);
      } else {
        canvas.drawCircle(p, 3.5, dot);
      }
    }
  }

  @override
  bool shouldRepaint(PriceHistoryPainter old) => !_same(old.values, values);

  static bool _same(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
