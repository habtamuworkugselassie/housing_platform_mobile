import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// The company's logo, drawn: each of the mark's three bars is traced and filled in turn, then the
/// name comes up under it. The website's opening screen does the same (`BrandLogoDraw.vue`).
///
/// The bars are the logo's own shapes, measured from `assets/branding/ethio-build-connect-logo.png`
/// (a 1024 square); the name is the wordmark picture, placed where the logo has it (its top edge
/// carries the tip of the third bar). On the dark screen the logo's dark bars are white, as in the
/// wordmark. Nothing moves for a reader who asked for less motion.
class BrandLogoDraw extends StatefulWidget {
  final double height;
  const BrandLogoDraw({super.key, required this.height});

  /// The part of the logo picture that is drawn: left 364, top 165, 352 wide, 647 high.
  static const box = Rect.fromLTWH(364, 165, 352, 647);

  /// How long the drawing takes; what follows it (the sponsors) starts after.
  static const duration = Duration(milliseconds: 1200);

  @override
  State<BrandLogoDraw> createState() => _BrandLogoDrawState();
}

class _BrandLogoDrawState extends State<BrandLogoDraw> with SingleTickerProviderStateMixin {
  late final AnimationController _draw = AnimationController(vsync: this, duration: BrandLogoDraw.duration);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _draw.value = 1;
    } else if (!_draw.isAnimating && _draw.value == 0) {
      _draw.forward();
    }
  }

  @override
  void dispose() {
    _draw.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const box = BrandLogoDraw.box;
    final name = CurvedAnimation(parent: _draw, curve: const Interval(0.62, 1, curve: Curves.easeOut));
    return Semantics(
      label: 'Ethio Build Connect',
      image: true,
      child: ExcludeSemantics(
        child: SizedBox(
          height: widget.height,
          width: widget.height * box.width / box.height,
          child: FittedBox(
            child: SizedBox(
              width: box.width,
              height: box.height,
              child: Stack(
                children: [
                  Positioned.fill(child: CustomPaint(painter: _BarsPainter(_draw))),
                  // The wordmark picture is 352 x 217 and starts 430 below the top of the box.
                  Positioned(
                    left: 0,
                    top: 430,
                    width: 352,
                    height: 217,
                    child: FadeTransition(
                      opacity: name,
                      child: SlideTransition(
                        position: Tween(begin: const Offset(0, 0.05), end: Offset.zero).animate(name),
                        child: Image.asset('assets/branding/ethio-build-connect-wordmark.png', fit: BoxFit.fill),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BarsPainter extends CustomPainter {
  final Animation<double> draw;
  _BarsPainter(this.draw) : super(repaint: draw);

  /// The logo's violet (its middle bar).
  static const _violet = Color(0xFF8655FF);

  static Path _bar(List<double> p) {
    final path = Path()..moveTo(p[0] - 364, p[1] - 165);
    for (var i = 2; i < p.length; i += 2) {
      path.lineTo(p[i] - 364, p[i + 1] - 165);
    }
    return path..close();
  }

  static final _bars = [
    _bar([370, 207, 432, 172, 432, 257, 604, 356, 604, 423, 370, 291]),
    _bar([370, 322, 604, 456, 604, 525, 370, 391]),
    _bar([370, 422, 604, 556, 604, 625, 370, 491]),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < _bars.length; i++) {
      final color = i == 1 ? _violet : Colors.white;
      // Each bar starts a little after the one above it: traced first, then filled.
      final start = i * 0.16;
      final traced = Curves.easeOut.transform(((draw.value - start) / 0.4).clamp(0.0, 1.0));
      final filled = ((draw.value - start - 0.28) / 0.25).clamp(0.0, 1.0);
      if (traced <= 0) continue;
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round
        ..color = color;
      for (final PathMetric m in _bars[i].computeMetrics()) {
        canvas.drawPath(m.extractPath(0, m.length * traced), line);
      }
      if (filled > 0) canvas.drawPath(_bars[i], Paint()..color = color.withValues(alpha: filled));
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.draw != draw;
}

/// Draws [child] in: its frame is traced, then it is uncovered from the left. Used for a sponsor's
/// logo on the opening screen; [after] is how long it waits (the company's logo is drawn first,
/// then each sponsor in turn).
class DrawnIn extends StatefulWidget {
  final Widget child;
  final Duration after;
  final double radius;
  const DrawnIn({super.key, required this.child, this.after = Duration.zero, this.radius = 14});

  static const _own = Duration(milliseconds: 800);

  @override
  State<DrawnIn> createState() => _DrawnInState();
}

class _DrawnInState extends State<DrawnIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.after + DrawnIn._own);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
    } else if (!_c.isAnimating && _c.value == 0) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = _c.duration!.inMilliseconds;
    final from = widget.after.inMilliseconds / total;
    final frame = CurvedAnimation(parent: _c, curve: Interval(from, from + (1 - from) * 0.65, curve: Curves.easeOut));
    final uncover = CurvedAnimation(parent: _c, curve: Interval(from + (1 - from) * 0.4, 1, curve: Curves.easeOut));
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) => CustomPaint(
        foregroundPainter: _FramePainter(frame.value, widget.radius),
        child: ClipRect(
          clipper: _FromLeft(uncover.value),
          child: child,
        ),
      ),
      child: widget.child,
    );
  }
}

class _FromLeft extends CustomClipper<Rect> {
  final double part;
  _FromLeft(this.part);

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width * part, size.height);

  @override
  bool shouldReclip(_FromLeft old) => old.part != part;
}

class _FramePainter extends CustomPainter {
  final double part;
  final double radius;
  _FramePainter(this.part, this.radius);

  @override
  void paint(Canvas canvas, Size size) {
    if (part <= 0) return;
    final frame = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)).deflate(1));
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = AppTheme.goldBright;
    for (final m in frame.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * part), line);
    }
  }

  @override
  bool shouldRepaint(_FramePainter old) => old.part != part;
}
