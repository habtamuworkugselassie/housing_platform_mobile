import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Opens [urls] full screen, on top of everything, at [start]: swipe between photos, pinch to
/// zoom, and a close button that is always visible (the system back closes it too).
Future<void> showPhotoViewer(BuildContext context, List<String> urls, {int start = 0, String? title}) {
  if (urls.isEmpty) return Future.value();
  return Navigator.of(context, rootNavigator: true).push(PageRouteBuilder<void>(
    opaque: true,
    fullscreenDialog: true,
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

  @override
  Widget build(BuildContext context) {
    final many = widget.urls.length > 1;
    return Scaffold(
      key: const Key('photo-viewer'),
      backgroundColor: const Color(0xFF1E1036),
      body: SafeArea(
        child: Stack(children: [
          PageView.builder(
            controller: _pages,
            itemCount: widget.urls.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (_, i) => InteractiveViewer(
              minScale: 1,
              maxScale: 4,
              child: Center(
                child: Image.network(widget.urls[i],
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Icon(LucideIcons.imageOff, color: Colors.white54, size: 48)),
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 72,
            top: 18,
            child: Text(
              [if (many) '${_index + 1} / ${widget.urls.length}', if (widget.title != null) widget.title!].join('  ·  '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: Material(
              color: Colors.black54,
              shape: const CircleBorder(side: BorderSide(color: Colors.white30)),
              child: IconButton(
                key: const Key('photo-viewer-close'),
                tooltip: trn('Close'),
                icon: const Icon(LucideIcons.x, color: Colors.white),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
