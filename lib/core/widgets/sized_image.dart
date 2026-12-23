import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Pictures from the server, read no larger than the screen can show.
///
/// A photo is kept in memory at the size it is read, not the size it is drawn: a 3500 x 2300
/// photo takes 32 MB however small its box. A company page with 38 properties read 81 of them
/// whole, over a gigabyte, and the phone closed the app. So every picture from the network is
/// read through here, at the width of its box (or of the screen when no width is given).
///
/// Use [netImage] for `Image.network`, [sizedNetworkImage] for `NetworkImage`, and
/// [decodeWidth] for `CachedNetworkImage(memCacheWidth:)`. `test/sized_image_test.dart` fails on a
/// picture read any other way.

/// The widest a picture is ever read, in pixels: enough for a sharp full-screen photo.
const maxDecodeWidth = 1440;

/// How many pixels wide to read a picture shown [width] logical pixels wide; the screen's width
/// when it is not known. Rounded up to a step, so near sizes share one copy in memory.
int decodeWidth([double? width]) {
  var ratio = 3.0;
  var screen = 360.0;
  try {
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    ratio = view.devicePixelRatio;
    screen = view.physicalSize.width / ratio;
  } catch (_) {}
  final logical = width == null || !width.isFinite || width <= 0 ? screen : math.min(width, screen);
  final pixels = (logical * ratio / 120).ceil() * 120;
  return pixels.clamp(120, maxDecodeWidth);
}

/// A picture from the network, read at the size it is shown. A smaller picture is never enlarged.
/// [zoomable] is for the one picture a person opens to look at closely: it is read at the widest
/// size allowed, so pinching in stays sharp.
ImageProvider sizedNetworkImage(String url, {double? width, bool zoomable = false}) => ResizeImage(
      NetworkImage(url),
      width: zoomable ? maxDecodeWidth : decodeWidth(width),
      policy: ResizeImagePolicy.fit,
    );

/// `Image.network`, read at the size it is shown. [width] also sizes the box, as there.
Image netImage(
  String url, {
  Key? key,
  double? width,
  double? height,
  bool zoomable = false,
  BoxFit? fit,
  AlignmentGeometry alignment = Alignment.center,
  Color? color,
  BlendMode? colorBlendMode,
  bool gaplessPlayback = false,
  FilterQuality filterQuality = FilterQuality.medium,
  String? semanticLabel,
  bool excludeFromSemantics = false,
  ImageLoadingBuilder? loadingBuilder,
  ImageFrameBuilder? frameBuilder,
  ImageErrorWidgetBuilder? errorBuilder,
}) =>
    Image(
      key: key,
      image: sizedNetworkImage(url, width: width, zoomable: zoomable),
      width: width,
      height: height,
      fit: fit,
      alignment: alignment,
      color: color,
      colorBlendMode: colorBlendMode,
      gaplessPlayback: gaplessPlayback,
      filterQuality: filterQuality,
      semanticLabel: semanticLabel,
      excludeFromSemantics: excludeFromSemantics,
      loadingBuilder: loadingBuilder,
      frameBuilder: frameBuilder,
      errorBuilder: errorBuilder,
    );
