import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:neforum_core/neforum_core.dart' hide Visibility;

import '../../media/caption_fonts.dart';
import '../../media/caption_overlay.dart';
import '../../media/caption_style.dart';
import '../../media/photo_text.dart';
import '../../state/captioned_photos.dart';
import '../../state/composer.dart';
import '../../state/providers.dart';
import 'caption_editor_sheet.dart';

/// The words each photo of the preview [p] is posted with, by media id
/// ([wordsOnPhotos]); empty where text on photos is off for the network.
/// [media]: files outside the preview's own list (a series' later posts).
Map<String, WordsOnPhoto> wordsOnPreview(WidgetRef ref, TargetPreview p, {List<MediaAttachment> media = const []}) {
  final composer = ref.watch(composerProvider);
  final settings = ref.watch(settingsProvider);
  final edited = hasPhotoTexts(composer.media);
  if (!captionOnPhotoFor(p.descriptor.id, settings, composer.captionOnPhoto, edited: edited)) return const {};
  final own = p.variant.media;
  final post = composer.toPost(id: 'preview', status: PostStatus.draft, now: DateTime.now());
  return wordsOnPhotos(
    post,
    p.target,
    p.descriptor,
    // The automatic caption goes on the first photo of the whole post.
    [
      ...own,
      if (edited)
        for (final m in media)
          if (!own.any((o) => o.id == m.id)) m,
    ],
    captionStyleFor(composer.captionStyle, settings),
  );
}

/// A photo as the file a network gets: [file] fitted to its shape and with
/// [on] written on it, or both in the network's whole [blockFrame] when the
/// words go in a block above the photo. Laid out by the code that makes the
/// saved copy ([renderCaptionedPhoto]), at the file's own size, so the letters
/// sit in the same places at any size on screen. Fills its box, which
/// should have the file's shape ([PhotoInFrame] sees to it).
class PhotoWithText extends ConsumerWidget {
  const PhotoWithText({super.key, required this.platformId, required this.file, this.original, this.on, this.blockFrame});

  final String platformId;

  /// The file, or the composer's stand-in for a fitted copy.
  final MediaAttachment file;

  /// The photo the user attached, when [file] stands for a fitted copy of it.
  final MediaAttachment? original;
  final WordsOnPhoto? on;

  /// The network's whole frame (width / height), where it has one.
  final double? blockFrame;

  /// The shape of what is posted.
  static double? aspectOf(MediaAttachment file, WordsOnPhoto? on, double? blockFrame) =>
      on != null && on.style.placement == CaptionPlacement.blockAbove && blockFrame != null ? blockFrame : file.aspectRatio;

  /// The pixels the words are written on.
  static Size _pixels(MediaAttachment file, double aspect) {
    final w = file.width, h = file.height;
    if (w == null || h == null || w <= 0 || h <= 0) return Size(1080, 1080 / aspect);
    final scale = math.min(1.0, kCaptionedMaxSide / math.max(w, h));
    return Size(w * scale, h * scale);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fit = ref.watch(settingsProvider.select((s) => s.photoFit));
    final on = this.on;
    if (on != null) ref.watch(captionFontReadyProvider(on.style.customFont)); // loads the font
    if (on != null && on.style.placement == CaptionPlacement.blockAbove && blockFrame != null) {
      return CaptionBlockFrame(platformId: platformId, photo: original ?? file, text: on.words, style: on.style, fit: fit, frameAspect: blockFrame);
    }
    return LayoutBuilder(builder: (context, c) {
      final aspect = file.aspectRatio ?? c.maxWidth / c.maxHeight;
      return Stack(fit: StackFit.expand, children: [
        _FittedPhoto(file: file, original: original, mode: fit, size: Size(c.maxWidth, c.maxHeight)),
        if (on != null)
          FittedBox(
            fit: BoxFit.fill,
            child: SizedBox.fromSize(
              size: _pixels(file, aspect),
              child: CustomPaint(
                painter: CaptionOverlayPainter(
                  text: on.words,
                  font: on.style.font.resolve(platformId),
                  style: on.style,
                  safe: captionSafeArea(platformId, aspect),
                ),
              ),
            ),
          ),
      ]);
    });
  }
}

/// [PhotoWithText] in a frame of another shape, the way a network's feed shows
/// it: filling the frame, cut at the sides ([BoxFit.cover]), or whole on
/// black ([BoxFit.contain]).
class PhotoInFrame extends StatelessWidget {
  const PhotoInFrame({super.key, required this.platformId, required this.file, this.original, this.on, this.blockFrame, this.fit = BoxFit.cover});

  final String platformId;
  final MediaAttachment file;
  final MediaAttachment? original;
  final WordsOnPhoto? on;
  final double? blockFrame;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final frame = Size(c.maxWidth, c.maxHeight);
        final aspect = PhotoWithText.aspectOf(file, on, blockFrame) ?? frame.width / frame.height;
        final width = fit == BoxFit.contain ? math.min(frame.width, frame.height * aspect) : math.max(frame.width, frame.height * aspect);
        return Stack(children: [
          if (fit == BoxFit.contain) const Positioned.fill(child: ColoredBox(color: Colors.black)),
          Positioned.fromRect(
            rect: Rect.fromCenter(center: frame.center(Offset.zero), width: width, height: width / aspect),
            child: PhotoWithText(platformId: platformId, file: file, original: original, on: on, blockFrame: blockFrame),
          ),
        ]);
      });
}

/// A photo the way it is fitted to a network's shape: whole on a blur or
/// colour fill, or cut to it; a photo that goes as it is fills its box.
class _FittedPhoto extends ConsumerWidget {
  const _FittedPhoto({required this.file, required this.original, required this.mode, required this.size});

  final MediaAttachment file;
  final MediaAttachment? original;
  final PhotoFitMode mode;
  final Size size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storage = ref.read(servicesProvider).storage;
    final source = original ?? file;
    final frame = size.width / size.height;
    Widget picture(BoxFit fit) => storage.image(source.path, fit: fit, cacheWidth: decodeWidthFor(context, source.aspectRatio, size, fit));
    if (original == null || (mode != PhotoFitMode.pad && mode != PhotoFitMode.color)) return picture(BoxFit.cover);
    final vertical = (source.aspectRatio ?? frame) > frame;
    final Widget background;
    if (mode == PhotoFitMode.color) {
      final edges = ref.watch(photoEdgeColoursProvider((source.path, vertical))).value;
      background = edges == null
          ? const ColoredBox(color: Colors.black)
          : DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: vertical ? Alignment.topCenter : Alignment.centerLeft,
                  end: vertical ? Alignment.bottomCenter : Alignment.centerRight,
                  colors: [Color(0xFF000000 | edges.start), Color(0xFF000000 | edges.end)],
                ),
              ),
            );
    } else {
      background = ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 18, sigmaY: 18, tileMode: TileMode.clamp),
        child: storage.image(source.path, fit: BoxFit.cover, cacheWidth: 120),
      );
    }
    return Stack(fit: StackFit.expand, children: [background, picture(BoxFit.contain)]);
  }
}
