import 'package:flutter/painting.dart';
import 'package:neforum_core/neforum_core.dart' show EmphasisRun;

import '../state/settings.dart' show TextCardAlignment;
import 'aligned_text.dart';

// The outline around letters, shared by the card designer and the text on
// photos. The words are drawn twice: first as a stroke twice as wide as the
// outline (its inner half ends up under the letters), then filled.

/// [base] drawn as the outline of its letters: [width] pixels of [color]
/// around them. Round joins, so sharp corners grow no spikes.
TextStyle outlineStyle(TextStyle base, {required double width, required Color color}) => base.copyWith(
      foreground: Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width * 2
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );

/// [base] for the letters drawn over an outline of [width]. The shadow belongs
/// to the outline, under everything: drawn again here it would fall on the
/// outline itself and darken it.
TextStyle fillStyle(TextStyle base, {required double width}) =>
    width > 0 && (base.shadows ?? const []).isNotEmpty ? base.copyWith(shadows: const []) : base;

/// The outline of words already laid out within [maxWidth] in [style]: the
/// same words broken into the same lines. Null when [width] is 0.
AlignedText? layoutOutline(
  String words, {
  required TextStyle style,
  required double width,
  required Color color,
  required TextCardAlignment alignment,
  required TextDirection direction,
  required double maxWidth,
  int? maxLines,
  bool fill = false,
  TextStyle Function(EmphasisRun run)? Function(TextStyle base)? emphasis,
}) {
  if (width <= 0) return null;
  final stroke = outlineStyle(style, width: width, color: color);
  return AlignedText(words, style: stroke, alignment: alignment, direction: direction, maxLines: maxLines, emphasis: emphasis?.call(stroke))
    ..layout(maxWidth, fill: fill);
}