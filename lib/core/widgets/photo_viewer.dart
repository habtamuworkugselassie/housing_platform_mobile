import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/theme.dart';
import 'sized_image.dart';

/// Opens [urls] full screen, on top of everything, at [start]: the page behind dark and blurred, a
/// plain close button top right that is always visible (back closes it too), round arrows at the
/// sides, "3 / 12" at the bottom; swipe between photos and pinch to zoom.
Future<void> showPhotoViewer(BuildContext context, List<String> urls, {int start = 0, String? title}) {
  if (urls.isEmpty) return Future.value();
  return Navigator.of(context, rootNavigator: true).push(PageRouteBuilder<void>(
    opaque: false,
    fullscreenDialog: true,
    barrierColor: Colors.transparent,
    pageBuilder: (_, __, ___) => PhotoViewer(urls: urls, start: start, title: title),
    transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
  ));
}

/// The full-screen photos; see [showPhotoViewer].
class PhotoViewer extends StatefulWidget {
  final List<String> urls;
  final int start;
  final String? title;
  const PhotoViewer({super.key, required this.urls, this.start = 0, this.title});

  @override
  State<PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<PhotoViewer> {
  late final PageController _pages = PageController(initialPage: widget.start.clamp(0, widget.urls.length - 1));
  late int _index = widget.start.clamp(0, widget.urls.length - 1);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int step) {
    final n = widget.urls.length;
    _pages.animateToPage((_index + step + n) % n, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  Widget _arrow(IconData icon, String key, VoidCallback onTap) => ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: Material(
            color: AppTheme.brandDeep.withValues(alpha: 0.55),
            child: InkWell(
              key: Key(key),
              onTap: onTap,
              child: SizedBox(width: 52, height: 52, child: Icon(icon, color: Colors.white, size: 30)),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final many = widget.urls.length > 1;
    return Scaffold(
      key: const Key('photo-viewer'),
      backgroundColor: Colors.transparent,
      body: Stack(children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: Container(color: AppTheme.brandDeep.withValues(alpha: 0.9)),
            ),
          ),
        ),
        SafeArea(
          child: Stack(children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 64),
              child: PageView.builder(
                controller: _pages,
                itemCount: widget.urls.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (_, i) => InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  child: Center(
                    child: netImage(widget.urls[i], zoomable: true,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Icon(LucideIcons.imageOff, color: Colors.white54, size: 48)),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 4,
              right: 4,
              child: IconButton(
                key: const Key('photo-viewer-close'),
                tooltip: trn('Close'),
                iconSize: 34,
                icon: const Icon(LucideIcons.x, color: Colors.white),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            if (many) ...[
              Positioned(left: 8, top: 0, bottom: 0, child: Center(child: _arrow(LucideIcons.chevronLeft, 'photo-viewer-prev', () => _go(-1)))),
              Positioned(right: 8, top: 0, bottom: 0, child: Center(child: _arrow(LucideIcons.chevronRight, 'photo-viewer-next', () => _go(1)))),
            ],
            Positioned(
              left: 16,
              right: 16,
              bottom: 12,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (widget.title != null) ...[
                  Text(widget.title!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 13)),
                  const SizedBox(height: 8),
                ],
                if (many)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppTheme.brandPanel.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Text('${_index + 1} / ${widget.urls.length}',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  ),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}
