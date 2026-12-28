import 'package:flutter/material.dart';

import '../../../core/models/reservation_model.dart';
import '../../../core/network/media_helper.dart';
import '../../../core/widgets/sized_image.dart';

/// The Expo hall drawn like the website's floor plan: the zones and fixtures (entrance, stage,
/// first aid, cafeteria, feature area) with the booth grid over them, pinch-to-zoom and drag-to-pan.
/// A booth a confirmed exhibitor holds shows the company's logo and tint; tapping it reveals the
/// company. Read-only — nothing is picked here.
class HallMap extends StatefulWidget {
  final List<Booth> booths;
  final String? focusedCode;
  final ValueChanged<Booth>? onReveal;

  const HallMap({super.key, required this.booths, this.focusedCode, this.onReveal});

  @override
  State<HallMap> createState() => _HallMapState();
}

// Geometry in logical units, mirroring the website's plan.
const double _w = 640, _h = 420, _pad = 8, _sideW = 74, _topH = 34;
const double _leftFeatureH = 70, _stageH = 70, _aidH = 48;
const double _cell = 30, _gap = 3, _blockGap = 14;
const double _gridY = _pad + _topH + 14;
const double _gridH = 10 * _cell + 9 * _gap;
const double _ds = 0.72; // display scale: booths large enough to read, the rest pans/zooms.

Map<int, double> _columnX() {
  final xs = <int, double>{};
  var x = _pad + _sideW + 10;
  xs[0] = x;
  x += _cell + _blockGap;
  for (final group in [
    ([1, 2], 2),
    ([3, 4, 5], 3),
    ([6, 7, 8], 3),
    ([9, 10], 2),
  ]) {
    final cols = group.$1;
    for (var i = 0; i < cols.length; i++) {
      xs[cols[i]] = x + i * (_cell + _gap);
    }
    x += group.$2 * (_cell + _gap) - _gap + _blockGap;
  }
  xs[11] = x;
  return xs;
}

class _Placed {
  final Booth b;
  final double x, y, w, h;
  _Placed(this.b, this.x, this.y, this.w, this.h);
}

/// Font family for the painter's fixture labels. Null in the app (the platform default, matching
/// the booth-code widgets); tests set it so the off-screen render paints real glyphs, not boxes.
@visibleForTesting
String? debugHallMapFont;

class _HallMapState extends State<HallMap> with SingleTickerProviderStateMixin {
  final _controller = TransformationController();
  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 320));
  Animation<Matrix4>? _tween;
  Size _viewport = Size.zero;
  bool _didCenter = false;

  /// Open with the plan centred in the view, not flush to the left edge.
  void _centerInitial() {
    if (_didCenter || _viewport == Size.zero) return;
    _didCenter = true;
    const contentW = _w * _ds, contentH = _h * _ds;
    final tx = (_viewport.width - contentW) / 2;
    final ty = _viewport.height.isFinite && _viewport.height > contentH ? (_viewport.height - contentH) / 2 : 0.0;
    _controller.value = Matrix4.identity()..translate(tx, ty);
  }

  @override
  void initState() {
    super.initState();
    _anim.addListener(() {
      if (_tween != null) _controller.value = _tween!.value;
    });
  }

  @override
  void didUpdateWidget(HallMap old) {
    super.didUpdateWidget(old);
    if (widget.focusedCode != null && widget.focusedCode != old.focusedCode) {
      _centerOn(widget.focusedCode!);
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    _controller.dispose();
    super.dispose();
  }

  List<_Placed> get _placed {
    final colX = _columnX();
    return widget.booths.map((b) {
      final perimeter = b.col == 0 || b.col == 11;
      final slots = b.col == 0 ? 11 : 9;
      final h = perimeter ? (_gridH - (slots - 1) * _gap) / slots : _cell;
      final y = perimeter ? _gridY + (b.row - 1) * (h + _gap) : _gridY + (b.row - 1) * (_cell + _gap);
      return _Placed(b, (colX[b.col] ?? 0) * _ds, y * _ds, _cell * _ds, h * _ds);
    }).toList();
  }

  /// Bring a booth into the middle of the view, zoomed in a little.
  void _centerOn(String code) {
    if (_viewport == Size.zero) return;
    _Placed? p;
    for (final q in _placed) {
      if (q.b.code == code) {
        p = q;
        break;
      }
    }
    if (p == null) return;
    const ts = 1.9;
    final cx = p.x + p.w / 2, cy = p.y + p.h / 2;
    final target = Matrix4.identity()
      ..translate(_viewport.width / 2 - ts * cx, _viewport.height / 2 - ts * cy)
      ..scale(ts);
    _tween = Matrix4Tween(begin: _controller.value, end: target).animate(CurvedAnimation(parent: _anim, curve: Curves.easeInOut));
    _anim.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _viewport = Size(constraints.maxWidth, constraints.maxHeight.isFinite ? constraints.maxHeight : _h * _ds);
        if (!_didCenter) WidgetsBinding.instance.addPostFrameCallback((_) => _centerInitial());
        return InteractiveViewer(
          transformationController: _controller,
          constrained: false,
          minScale: 0.5,
          maxScale: 4,
          boundaryMargin: const EdgeInsets.all(80),
          child: SizedBox(
            width: _w * _ds,
            height: _h * _ds,
            child: Stack(
              children: [
                Positioned.fill(child: CustomPaint(painter: _HallPainter())),
                for (final p in _placed)
                  Positioned(
                    left: p.x,
                    top: p.y,
                    width: p.w,
                    height: p.h,
                    child: _BoothTile(
                      booth: p.b,
                      focused: widget.focusedCode == p.b.code,
                      onReveal: widget.onReveal,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

const _typeFill = {'STANDARD': Color(0xFFFFFFFF), 'CORNER': Color(0xFFE0F2FE), 'PREMIUM': Color(0xFFFFF7ED)};
const _typeStroke = {'STANDARD': Color(0xFFC4B5FD), 'CORNER': Color(0xFF0284C7), 'PREMIUM': Color(0xFFD97706)};

class _BoothTile extends StatelessWidget {
  final Booth booth;
  final bool focused;
  final ValueChanged<Booth>? onReveal;
  const _BoothTile({required this.booth, required this.focused, this.onReveal});

  @override
  Widget build(BuildContext context) {
    final named = booth.exhibitorName != null;
    final Color fill;
    Color text = const Color(0xFF2E1065);
    if (named) {
      fill = const Color(0xFFEDE9FE);
      text = const Color(0xFF4C1D95);
    } else if (booth.status == 'SOLD') {
      fill = const Color(0xFF9CA3AF);
      text = Colors.white;
    } else if (booth.status == 'HELD') {
      fill = const Color(0xFFFCD34D);
    } else if (booth.status == 'BLOCKED') {
      fill = const Color(0xFFE5E7EB);
      text = const Color(0xFF9CA3AF);
    } else {
      fill = _typeFill[booth.boothType] ?? Colors.white;
    }
    final border = focused
        ? const Color(0xFF6D28D9)
        : (named ? const Color(0xFF8B5CF6) : (_typeStroke[booth.boothType] ?? const Color(0xFFC4B5FD)));
    final logo = mediaUrl(booth.exhibitorLogoUrl);
    return GestureDetector(
      onTap: named && onReveal != null ? () => onReveal!(booth) : null,
      child: Container(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(4.5),
          border: Border.all(color: border, width: focused ? 2.5 : (named || booth.boothType != 'STANDARD' ? 1.4 : 0.8)),
          boxShadow: (named || focused)
              ? [BoxShadow(color: const Color(0xFF6D28D9).withValues(alpha: focused ? 0.28 : 0.16), blurRadius: focused ? 5 : 3, offset: const Offset(0, 1))]
              : null,
        ),
        child: Stack(
          children: [
            if (named)
              Positioned(
                left: 1,
                top: 1,
                child: Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(3),
                    border: Border.all(color: const Color(0xFFDDD6FE), width: 0.5),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: logo != null
                      ? netImage(logo, width: 11, height: 11, fit: BoxFit.contain, errorBuilder: (_, __, ___) => _initial(booth))
                      : _initial(booth),
                ),
              ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 1),
                child: Text(
                  booth.code,
                  style: TextStyle(fontSize: 7, fontWeight: FontWeight.w800, color: text, height: 1),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _initial(Booth b) => Center(
        child: Text(
          (b.exhibitorName ?? '?').substring(0, 1),
          style: const TextStyle(fontSize: 7, fontWeight: FontWeight.w800, color: Color(0xFF6D28D9)),
        ),
      );
}

/// The hall shell and its fixtures, drawn once behind the booths.
class _HallPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / (_w * _ds), sy = size.height / (_h * _ds);
    canvas.scale(sx * _ds, sy * _ds); // draw in logical units
    final fillP = Paint()..style = PaintingStyle.fill;
    final strokeP = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    void box(double x, double y, double w, double h, Color fill, [Color? stroke, double radius = 7]) {
      final r = RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(radius));
      canvas.drawRRect(r, fillP..color = fill);
      if (stroke != null) canvas.drawRRect(r, strokeP..color = stroke);
    }

    void label(String t, double cx, double cy, Color color, double fs, FontWeight fw, [double spacing = 0]) {
      final tp = TextPainter(
        text: TextSpan(text: t, style: TextStyle(color: color, fontSize: fs, fontWeight: fw, letterSpacing: spacing, fontFamily: debugHallMapFont)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(cx - tp.width / 2, cy - tp.height / 2));
    }

    // Hall floor.
    box(0, 0, _w, _h, const Color(0xFFFBFAFE), const Color(0xFFE4DEF2), 16);

    // Shaded zones behind each block, so the grid reads as organised halls A–D.
    final colX = _columnX();
    final zones = [
      (colX[1]!, colX[2]! + _cell, const Color(0xFFF3F0FE)),
      (colX[3]!, colX[5]! + _cell, const Color(0xFFFCFBFE)),
      (colX[6]!, colX[8]! + _cell, const Color(0xFFF3F0FE)),
      (colX[9]!, colX[10]! + _cell, const Color(0xFFFCFBFE)),
    ];
    for (final z in zones) {
      box(z.$1 - 5, _gridY - 7, z.$2 - z.$1 + 10, _gridH + 14, z.$3, null, 12);
    }

    const topW = _w - 2 * _pad;
    // Top lobby band.
    box(_pad, _pad, topW, _topH, const Color(0xFFEDE9FE), const Color(0xFFD6CCF5), 9);
    label('MAIN ENTRANCE · REGISTRATION LOBBY', _pad + topW / 2, _pad + _topH / 2, const Color(0xFF6D28D9), 8.5, FontWeight.w700, 0.6);
    // Feature area.
    box(_pad, _pad + _topH + 6, _sideW, _leftFeatureH, const Color(0xFFF1EDFB), const Color(0xFFDDD6FE), 9);
    label('Feature area', _pad + _sideW / 2, _pad + _topH + 6 + _leftFeatureH / 2, const Color(0xFF6B5B9A), 8, FontWeight.w500);
    // Stage.
    box(_pad, _h - _pad - _stageH, _sideW, _stageH, const Color(0xFF2E1065), const Color(0xFF4C1D95), 9);
    label('STAGE', _pad + _sideW / 2, _h - _pad - _stageH / 2, const Color(0xFFF4C977), 9.5, FontWeight.w800, 0.8);
    // First aid.
    box(_w - _pad - _sideW, _pad + _topH + 6, _sideW, _aidH, const Color(0xFFFFF1F2), const Color(0xFFFBCFD5), 9);
    label('First aid', _w - _pad - _sideW / 2, _pad + _topH + 6 + _aidH / 2, const Color(0xFFBE123C), 8.5, FontWeight.w700);
    // Cafeteria & lounge.
    box(_w - _pad - _sideW, _h - _pad - _stageH, _sideW, _stageH, const Color(0xFFFFF7ED), const Color(0xFFFBD9A8), 9);
    label('Cafeteria', _w - _pad - _sideW / 2, _h - _pad - _stageH / 2, const Color(0xFF94631C), 8, FontWeight.w600);

    // Block header pills A–D under the grid.
    final blocks = {'A': (colX[1]! + _cell + _gap / 2), 'B': (colX[4]! + _cell / 2), 'C': (colX[7]! + _cell / 2), 'D': (colX[9]! + _cell + _gap / 2)};
    blocks.forEach((name, x) {
      box(x - 10, _gridY + _gridH + 3, 20, 14, const Color(0xFFEDE9FE), const Color(0xFFD6CCF5), 7);
      label(name, x, _gridY + _gridH + 10, const Color(0xFF6D28D9), 9.5, FontWeight.w800);
    });
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
