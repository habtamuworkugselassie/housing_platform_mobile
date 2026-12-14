import 'package:flutter/material.dart' as m;
import 'package:flutter/widgets.dart';

import 'i18n.dart';

/// The app's `Text`: the same as Flutter's, except that the string is shown in the current
/// language. Files import `material.dart` with `hide Text` and this file beside it, so every
/// plain `Text('...')` in the app is translated without each one asking for it, and it can
/// still be `const`.
///
/// Text that is data (a name, a price, an address) simply has no translation and shows as it is.
/// [Text.rich] is passed through untranslated: its pieces are usually data.
class Text extends StatelessWidget {
  final String? data;
  final InlineSpan? textSpan;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;
  final bool? softWrap;
  final String? semanticsLabel;
  final TextScaler? textScaler;

  const Text(
    String this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.softWrap,
    this.semanticsLabel,
    this.textScaler,
  }) : textSpan = null;

  const Text.rich(
    InlineSpan this.textSpan, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.softWrap,
    this.semanticsLabel,
    this.textScaler,
  }) : data = null;

  @override
  Widget build(BuildContext context) {
    if (textSpan != null) {
      return m.Text.rich(textSpan!,
          style: style,
          textAlign: textAlign,
          maxLines: maxLines,
          overflow: overflow,
          softWrap: softWrap,
          semanticsLabel: semanticsLabel,
          textScaler: textScaler);
    }
    return m.Text(
      tr(data!),
      style: style,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
      softWrap: softWrap,
      semanticsLabel: semanticsLabel,
      textScaler: textScaler,
    );
  }
}
