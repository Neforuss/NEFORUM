import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show Bidi;
import 'package:neforum_core/neforum_core.dart' show PhotoFitMode;

import '../state/settings.dart' show TextCardAlignment;
import 'aligned_text.dart';
import 'caption_fonts.dart';
import 'caption_style.dart';
import 'emoji_text.dart';
import 'outlined_text.dart';
import 'photo_composite.dart';
import 'photo_pixels.dart';
import 'text_card.dart';

/// The caption written onto a photo for Instagram and TikTok, the way their
/// own text tools set it: by default the network's font, white on a dark
/// rounded label, centred low on the picture, clear of the network's buttons
/// when the photo fills the screen. Everything else comes from the
/// [CaptionStyle]: top, middle or bottom, size, colours, alignment, font.
/// Measurements scale with the width (1080 px reference), so the composer
/// preview and the saved photo match.
class CaptionOverlayPainter extends CustomPainter {
  /// Repaints when a caption font finishes loading ([captionFontsRevision]).
  CaptionOverlayPainter({required this.text, required this.font, this.style = const CaptionStyle(), this.safe = EdgeInsets.zero})
      : super(repaint: captionFontsRevision);

  final String text;

  /// Already resolved for the network ([TextCardFont.resolve]).
  final TextCardFont font;
  final CaptionStyle style;

  /// Room the network's buttons take, in pixels at 1080 wide.
  final EdgeInsets safe;

  @override
  void paint(Canvas canvas, Size size) {
    // Words that are only emoji this device cannot draw leave no empty label.
    final words = EmojiSupport.withoutMissing(text).trim();
    if (words.isEmpty) return;
    final layout = CaptionOverlayLayout.measure(words: words, style: style, font: font, size: size, safe: safe);
    if (style.bar) {
      canvas.drawRect(layout.box, Paint()..color = kCaptionBarColor);
    } else if (style.background != CaptionBackground.none) {
      canvas.drawRRect(RRect.fromRectAndRadius(layout.box, Radius.circular(18 * size.width / 1080)), Paint()..color = style.backgroundFill);
    }
    layout.paintWords(canvas);
    layout.dispose();
  }

  @override
  bool shouldRepaint(CaptionOverlayPainter old) => old.text != text || old.font != font || old.style != style || old.safe != safe;
}

/// The black bar behind the words ([CaptionStyle.bar]).
const Color kCaptionBarColor = Color(0x99000000);

/// Where the words written over a photo of [size] go, and the label or bar
/// behind them: what [CaptionOverlayPainter] draws, and what the photo editor
/// drags.
class CaptionOverlayLayout {
  CaptionOverlayLayout._(this.box, this.stops, this.lowest, this.highest, this._words, this._origin);

  factory CaptionOverlayLayout.measure(
      {required String words, required CaptionStyle style, required TextCardFont font, required Size size, EdgeInsets safe = EdgeInsets.zero}) {
    final u = size.width / 1080;
    final margin = 56 * u;
    final outline = style.outlineWidth * u;
    final padX = style.padding * u + outline;
    var left = margin + safe.left * u;
    var right = size.width - margin - safe.right * u;
    if (style.bar) {
      // The bar is centred on the photo, so its words keep as far from the
      // left edge as the network's buttons make them keep from the right.
      final side = math.max(safe.left, safe.right) * u;
      left = margin + side;
      right = size.width - margin - side;
    }
    final top = margin + safe.top * u;
    final bottom = size.height - margin - safe.bottom * u;
    final maxW = math.max(10.0, right - left - padX * 2);
    final maxH = size.height * (style.fixedSize ? 0.6 : 0.34);
    final direction = Bidi.detectRtlDirectionality(words) ? TextDirection.rtl : TextDirection.ltr;
    final look = style.bar ? style.copyWith(alignment: TextCardAlignment.center) : style;

    final lines = _fitWords(words, look, font, direction, u, maxW, maxH, largest: 60, smallest: 34, step: 3);
    // How far tall letters (a capital with an accent) and their outline reach
    // out of tightly set lines.
    final reach = math.max(0.0, (1.5 - style.lineSpacing) / 2 * lines.fontSize) + outline;
    var padY = style.padding * 0.6 * u + outline;
    if (style.bar) padY = math.max(padY, math.max(18 * u + outline, reach));
    final boxW = lines.width + padX * 2, boxH = lines.height + padY * 2;
    final boxLeft = left + (right - left - boxW) * alignmentAnchor(look.alignment, direction);
    double topAt(CaptionPlacement p) => switch (p) {
          CaptionPlacement.top => top,
          CaptionPlacement.middle => ((size.height - boxH) / 2).clamp(top, math.max(top, bottom - boxH)).toDouble(),
          _ => bottom - boxH,
        };
    // Moved to an edge, the words stop where they still show whole.
    final spill = math.max(0.0, reach - padY);
    final first = math.min(spill, math.max(0.0, (size.height - boxH) / 2));
    final last = math.max(first, size.height - boxH - first);
    double middleOf(double boxTop) => (boxTop + boxH / 2) / size.height;
    final position = style.position;
    final boxTop = position == null ? topAt(style.placement) : (position * size.height - boxH / 2).clamp(first, last).toDouble();
    return CaptionOverlayLayout._(
      style.bar ? Rect.fromLTWH(0, boxTop, size.width, boxH) : Rect.fromLTWH(boxLeft, boxTop, boxW, boxH),
      {for (final p in const [CaptionPlacement.top, CaptionPlacement.middle, CaptionPlacement.bottom]) p: middleOf(topAt(p))},
      middleOf(first),
      middleOf(last),
      lines,
      Offset(boxLeft + padX, boxTop + padY),
    );
  }

  /// The label or bar; without either, the room the words take.
  final Rect box;

  /// The middle of the box at each placement, as a [CaptionStyle.position].
  final Map<CaptionPlacement, double> stops;

  /// The least and the greatest position that keep the words on the photo.
  final double lowest;
  final double highest;

  final _FittedWords _words;
  final Offset _origin;

  void paintWords(Canvas canvas) => _words.paint(canvas, _origin);

  void dispose() => _words.dispose();
}

/// Words laid out at [fontSize], with the outline drawn under them, and under
/// that the [shadow] of the outline.
class _FittedWords {
  _FittedWords(this.text, this.outline, this.fontSize, {this.shadow});
  final AlignedText text;
  final AlignedText? outline;
  final Shadow? shadow;
  final double fontSize;

  double get width => text.width;
  double get height => text.height;

  void paint(Canvas canvas, Offset at) {
    final outline = this.outline, shadow = this.shadow;
    if (outline != null && shadow != null) {
      // A text shadow has the shape of the letters, which the outline covers:
      // this one has the outline's. The blur of a layer, so emoji cast it too.
      canvas.saveLayer(
          null,
          Paint()
            ..imageFilter = ui.ImageFilter.blur(sigmaX: shadow.blurSigma, sigmaY: shadow.blurSigma, tileMode: TileMode.decal)
            ..colorFilter = ColorFilter.mode(shadow.color, BlendMode.srcIn));
      outline.paint(canvas, at + shadow.offset);
      canvas.restore();
    }
    outline?.paint(canvas, at);
    text.paint(canvas, at);
  }

  void dispose() {
    text.dispose();
    outline?.dispose();
  }
}

/// [words] laid out within [maxWidth], as large as fits in [maxHeight] (from
/// [largest] down to [smallest] pixels at 1080 wide), or at the style's fixed
/// size; cut with an ellipsis when even that is too tall.
_FittedWords _fitWords(String words, CaptionStyle style, TextCardFont font, TextDirection direction, double u, double maxWidth, double maxHeight,
    {required double largest, required double smallest, required double step}) {
  AlignedText layout(double fs, {int? maxLines}) => AlignedText(
        words,
        style: fillStyle(style.textStyle(font, fs, unit: u), width: style.outlineWidth),
        alignment: style.alignment,
        direction: direction,
        maxLines: maxLines,
      )..layout(maxWidth);

  var fs = style.fixedSize ? 60 * u * style.textScale! : largest * u;
  final minFs = smallest * u;
  var tp = layout(fs);
  while (!style.fixedSize && tp.height > maxHeight && fs > minFs) {
    tp.dispose();
    fs = math.max(minFs, fs - step * u);
    tp = layout(fs);
  }
  int? maxLines;
  if (tp.height > maxHeight) {
    maxLines = math.max(1, (maxHeight / (fs * style.lineSpacing)).floor());
    tp.dispose();
    tp = layout(fs, maxLines: maxLines);
  }
  final look = style.textStyle(font, fs, unit: u);
  final outline = layoutOutline(
    words,
    style: fillStyle(look, width: style.outlineWidth),
    width: style.outlineWidth * u,
    color: Color(style.outlineColor),
    alignment: style.alignment,
    direction: direction,
    maxWidth: maxWidth,
    maxLines: maxLines,
  );
  return _FittedWords(tp, outline, fs, shadow: outline == null ? null : look.shadows?.firstOrNull);
}

/// The safe area for a caption on a photo of [aspect] (width / height) on
/// [platformId]: a full-screen (9:16) photo has the network's buttons over
/// it, a feed photo does not.
EdgeInsets captionSafeArea(String platformId, double? aspect) =>
    aspect != null && aspect < 0.62 ? fullScreenSafeArea(platformId) : EdgeInsets.zero;

/// Longest side of a captioned photo. Instagram and TikTok scale photos to
/// about 1080 x 1920 anyway.
const int kCaptionedMaxSide = 2160;

/// Largest share of the frame's room (between the network's top bar and its
/// bottom lines) the words of a caption block take; longer words shrink, then
/// are cut, to stay within it.
const double kCaptionBlockMaxShare = 0.45;

/// The layout of caption blocks: 1.4.1 sizes the band to the words and puts
/// the photo right under them (`renderParameters` of the copies, so copies
/// made with the 1.4.0 layout are made again).
const int kCaptionBlockLayoutVersion = 2;

/// Pixel size of a network frame of [aspect] (width / height): 1080 wide.
Size captionFrameSize(double aspect) => Size(1080, (1080 / aspect).roundToDouble());

/// Where a caption block and the content below it go in a frame
/// ([CaptionPlacement.blockAbove]).
///
/// The words take the height they need (at most [kCaptionBlockMaxShare] of
/// the room, shrinking or cut to stay within it) and the frame's width less
/// its margins, the same on both sides, so centred words sit in the middle of
/// the frame: the network's side buttons are lower down, beside the photo.
/// When the content's shape is known ([contentAspect], width / height) and it
/// is shown whole, the photo or video comes right under the words, as wide
/// as the frame allows, and the two are centred together in the room between
/// the network's top bar and its bottom lines ([safe]): what is left over
/// goes above and below them, never between the words and the picture. When
/// the content is cut to fill ([crop]) or its shape is unknown, the words
/// start under the top bar and the content fills the rest of the frame.
class CaptionBlockLayout {
  CaptionBlockLayout._(this.frame, this.block, this.content, this._words, this._origin);

  factory CaptionBlockLayout.measure(
      {required String text,
      required CaptionStyle style,
      required TextCardFont font,
      required Size frame,
      EdgeInsets safe = EdgeInsets.zero,
      double? contentAspect,
      bool crop = false}) {
    final u = frame.width / 1080;
    final margin = 56 * u;
    final padY = (style.padding * 0.6 + 28) * u;
    final top = math.min(safe.top * u, frame.height * 0.3);
    final bottom = math.max(top + frame.height * 0.4, frame.height - safe.bottom * u);
    final room = bottom - top;
    final maxW = math.max(10.0, frame.width - margin * 2);
    final words = text.trim();
    final direction = Bidi.detectRtlDirectionality(words) ? TextDirection.rtl : TextDirection.ltr;
    final lines = _fitWords(words, style, font, direction, u, maxW, math.max(40 * u, room * kCaptionBlockMaxShare - padY * 2),
        largest: 64, smallest: 34, step: 3);
    final wordsH = lines.height + padY * 2;
    final Rect content;
    final double wordsTop;
    if (crop || contentAspect == null || contentAspect <= 0) {
      wordsTop = top;
      content = Rect.fromLTRB(0, top + wordsH, frame.width, frame.height);
    } else {
      final pictureH = math.max(1.0, math.min(frame.width / contentAspect, room - wordsH));
      wordsTop = top + math.max(0.0, (room - wordsH - pictureH) / 2);
      content = Rect.fromLTWH(0, wordsTop + wordsH, frame.width, pictureH);
    }
    final origin = Offset(margin + (maxW - lines.width) * alignmentAnchor(style.alignment, direction), wordsTop + padY);
    return CaptionBlockLayout._(frame, Rect.fromLTRB(0, 0, frame.width, content.top), content, lines, origin);
  }

  final Size frame;

  /// Everything above the content: the words and the frame's top.
  final Rect block;

  /// Where the words are drawn.
  Rect get words => _origin & Size(_words.width, _words.height);

  /// The rest of the frame, for the photo or video.
  final Rect content;

  final _FittedWords _words;
  final Offset _origin;

  void paintWords(Canvas canvas) => _words.paint(canvas, _origin);

  void dispose() => _words.dispose();
}

/// Paints a caption block's words over a whole frame ([CaptionBlockLayout]);
/// with [paintBackground], the band's colour behind them too.
class CaptionBlockPainter extends CustomPainter {
  /// Repaints when a caption font finishes loading ([captionFontsRevision]).
  CaptionBlockPainter(
      {required this.text,
      required this.font,
      required this.style,
      this.safe = EdgeInsets.zero,
      this.paintBackground = false,
      this.contentAspect,
      this.crop = false})
      : super(repaint: captionFontsRevision);

  final String text;

  /// Already resolved for the network ([TextCardFont.resolve]).
  final TextCardFont font;
  final CaptionStyle style;
  final EdgeInsets safe;
  final bool paintBackground;

  /// The photo's or video's shape and whether it is cut to fill
  /// ([CaptionBlockLayout.measure]).
  final double? contentAspect;
  final bool crop;

  @override
  void paint(Canvas canvas, Size size) {
    final layout = CaptionBlockLayout.measure(text: text, style: style, font: font, frame: size, safe: safe, contentAspect: contentAspect, crop: crop);
    if (paintBackground && style.background != CaptionBackground.none) canvas.drawRect(layout.block, Paint()..color = style.backgroundFill);
    layout.paintWords(canvas);
    layout.dispose();
  }

  @override
  bool shouldRepaint(CaptionBlockPainter old) =>
      old.text != text ||
      old.font != font ||
      old.style != style ||
      old.safe != safe ||
      old.paintBackground != paintBackground ||
      old.contentAspect != contentAspect ||
      old.crop != crop;
}

/// The photo in [bytes] with [text] written on it, as a JPEG. Null when the
/// photo cannot be read.
///
/// On the photo ([CaptionPlacement.isOverlay]): the photo keeps its own size
/// and the words go over it ([CaptionOverlayPainter]). In a block above
/// ([CaptionPlacement.blockAbove], with the network's [frameAspect]): a
/// picture of the whole frame, the block at the top and the whole photo
/// scaled into the rest ([CaptionBlockLayout]); with [fit] crop the photo is
/// cut to fill the rest instead. Room the photo leaves is filled the way
/// Settings fit photos: the photo's own colours for a colour fill, a soft blur
/// of it otherwise, under the style's background colour.
///
/// The engine only rasterizes the words ([rasterizeWordsLayer]); the photo is
/// placed, blurred and composited on the CPU ([composeCaptionedPhoto]). The
/// photo never becomes an engine image: on some Windows PCs reading back a
/// picture that held one never finished (NEFORUM 1.2.0).
Future<({Uint8List bytes, int width, int height})?> renderCaptionedPhoto(Uint8List bytes,
    {required String text,
    required TextCardFont font,
    required String platformId,
    CaptionStyle style = const CaptionStyle(),
    double? frameAspect,
    PhotoFitMode fit = PhotoFitMode.pad}) async {
  final px = await decodePhotoPixels(bytes, maxSide: kCaptionedMaxSide);
  if (px == null) return null;
  final block = style.placement == CaptionPlacement.blockAbove && frameAspect != null;
  final size = block ? captionFrameSize(frameAspect) : Size(px.width.toDouble(), px.height.toDouble());
  final width = size.width.round(), height = size.height.round();
  await EmojiSupport.prepare(text, usage: 'the caption on the photo');
  Rect? content;
  final words = await rasterizeWordsLayer(width, height, (canvas) {
    if (block) {
      final layout = CaptionBlockLayout.measure(
          text: text,
          style: style,
          font: font,
          frame: size,
          safe: captionSafeArea(platformId, frameAspect),
          contentAspect: px.width / px.height,
          crop: fit == PhotoFitMode.crop);
      content = layout.content;
      layout.paintWords(canvas);
      layout.dispose();
    } else {
      CaptionOverlayPainter(text: text, font: font, style: style, safe: captionSafeArea(platformId, px.width / px.height)).paint(canvas, size);
    }
  });
  final job = CaptionComposeJob(
    photo: px.rgba,
    photoWidth: px.width,
    photoHeight: px.height,
    words: words,
    width: width,
    height: height,
    content: content,
    fit: fit,
    topColor: px.topColor,
    bottomColor: px.bottomColor,
    backgroundArgb: style.background == CaptionBackground.none ? null : style.backgroundFill.toARGB32(),
  );
  return (bytes: await compute(composeCaptionedPhoto, job), width: width, height: height);
}

/// Everything [composeCaptionedPhoto] needs, sent to an isolate.
@immutable
class CaptionComposeJob {
  const CaptionComposeJob({
    required this.photo,
    required this.photoWidth,
    required this.photoHeight,
    required this.words,
    required this.width,
    required this.height,
    this.content,
    this.fit = PhotoFitMode.pad,
    this.topColor = 0,
    this.bottomColor = 0,
    this.backgroundArgb,
  });

  /// The photo as straight RGBA, upright.
  final Uint8List photo;
  final int photoWidth;
  final int photoHeight;

  /// The words layer: straight RGBA, [width] x [height], transparent around
  /// the words (and the label behind them, on the photo).
  final Uint8List words;
  final int width;
  final int height;

  /// Where the photo goes in a frame with a caption block above it
  /// ([CaptionBlockLayout.content]); null when the words go on the photo,
  /// which then fills the picture.
  final Rect? content;
  final PhotoFitMode fit;

  /// The photo's edge colours (0xRRGGBB), for a colour fill.
  final int topColor;
  final int bottomColor;

  /// The style's background colour over the whole frame, in a block above;
  /// null for none.
  final int? backgroundArgb;
}

/// The captioned photo of [job] as a JPEG (quality 92), composed on the CPU:
/// in a block above, the room around the photo (a blur of it, or its colours
/// for a colour fill), the style's background colour, the photo fitted (or
/// cut, for crop) into the content rectangle; then the words over it all.
/// Run with [compute].
Uint8List composeCaptionedPhoto(CaptionComposeJob job) {
  final frame = RgbFrame(job.width, job.height);
  final content = job.content;
  if (content == null) {
    frame.draw(job.photo, job.photoWidth, job.photoHeight, 0, 0);
  } else {
    if (job.fit == PhotoFitMode.color) {
      frame.fillVerticalGradient(job.topColor, job.bottomColor);
    } else {
      frame.coverWith(job.photo, job.photoWidth, job.photoHeight, sigma: 48 * job.width / 1080);
    }
    if (job.backgroundArgb != null) frame.blendColor(job.backgroundArgb!);
    final x = content.left.round(), y = content.top.round();
    final ({double x, double y, double w, double h}) src;
    final int w, h, dx, dy;
    if (job.fit == PhotoFitMode.crop) {
      w = content.right.round() - x;
      h = content.bottom.round() - y;
      src = coverSource(job.photoWidth, job.photoHeight, w.toDouble(), h.toDouble());
      dx = x;
      dy = y;
    } else {
      final scale = math.min(content.width / job.photoWidth, content.height / job.photoHeight);
      w = math.max(1, (job.photoWidth * scale).round());
      h = math.max(1, (job.photoHeight * scale).round());
      src = (x: 0, y: 0, w: job.photoWidth.toDouble(), h: job.photoHeight.toDouble());
      dx = (content.left + (content.width - w) / 2).round();
      dy = (content.top + (content.height - h) / 2).round();
    }
    if (w > 0 && h > 0) {
      final placed = resample(job.photo, job.photoWidth, job.photoHeight, 4, x: src.x, y: src.y, w: src.w, h: src.h, dw: w, dh: h);
      frame.draw(placed, w, h, dx, dy, premultiplied: true);
    }
  }
  frame.draw(job.words, job.width, job.height, 0, 0);
  return frame.encodeJpeg();
}

/// A caption block for a video, ready for the video compositor: a picture of
/// the whole frame that is transparent except for the block (its colour and
/// the words), the rectangle the video is scaled into, and the colour the
/// frame is filled with around the video.
@immutable
class CaptionBlockOverlay {
  const CaptionBlockOverlay({required this.png, required this.frameWidth, required this.frameHeight, required this.contentRect, required this.backgroundArgb});

  /// PNG with transparency, [frameWidth] x [frameHeight].
  final Uint8List png;
  final int frameWidth;
  final int frameHeight;

  /// Where the video goes (aspect kept, centred), in frame pixels.
  final Rect contentRect;

  /// Opaque ARGB filling the frame behind the video.
  final int backgroundArgb;
}

/// Renders the caption block for a video in a frame of [frameAspect] (TikTok
/// 9:16, Instagram 4:5, stories 9:16) on [platformId]: see
/// [CaptionBlockOverlay]. The block is drawn in [CaptionBlockOverlay.backgroundArgb],
/// so it matches the frame around the video; a style without a background
/// gets black. [videoAspect]: the video's shape (width / height), so it comes
/// right under the words ([CaptionBlockLayout]); null when it is not known.
Future<CaptionBlockOverlay> renderCaptionBlockOverlay(
    {required String text, required CaptionStyle style, required String platformId, required double frameAspect, double? videoAspect}) async {
  final size = captionFrameSize(frameAspect);
  await EmojiSupport.prepare(text, usage: 'the caption on the video');
  final layout = CaptionBlockLayout.measure(
    text: text,
    style: style,
    font: style.font.resolve(platformId),
    frame: size,
    safe: captionSafeArea(platformId, frameAspect),
    contentAspect: videoAspect,
  );
  final background = style.opaqueBackgroundArgb;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, Offset.zero & size);
  canvas.drawRect(layout.block, Paint()..color = Color(background));
  layout.paintWords(canvas);
  final content = layout.content;
  layout.dispose();
  final picture = recorder.endRecording();
  final width = size.width.round(), height = size.height.round();
  final image = await picture.toImage(width, height);
  picture.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  if (data == null) throw StateError('Could not read back the caption block');
  return CaptionBlockOverlay(
    png: data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    frameWidth: width,
    frameHeight: height,
    contentRect: content,
    backgroundArgb: background,
  );
}
