// Text on photos (1.5): the pixels of the saved copies (black bar, outline,
// height, shadow), the editor's picture against the saved one at every shape,
// each photo's own words on any network, and what 1.4.4 saved.

import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:neforum_app/media/caption_overlay.dart';
import 'package:neforum_app/media/caption_style.dart';
import 'package:neforum_app/media/card_design.dart';
import 'package:neforum_app/media/card_renderer.dart';
import 'package:neforum_app/media/photo_text.dart';
import 'package:neforum_app/media/text_card.dart';
import 'package:neforum_app/state/captioned_photos.dart';
import 'package:neforum_app/state/composer.dart';
import 'package:neforum_app/state/composer_draft.dart';
import 'package:neforum_app/state/fitted_photos.dart';
import 'package:neforum_app/state/providers.dart';
import 'package:neforum_app/state/services.dart';
import 'package:neforum_app/state/settings.dart';
import 'package:neforum_app/ui/compose/photo_with_text.dart';
import 'package:neforum_core/neforum_core.dart' hide Visibility;

import 'photo_editor_support.dart';

const _plain = CaptionStyle(background: CaptionBackground.none);
const _bar = CaptionStyle(bar: true);

Future<img.Image> _render(CaptionStyle style, {String text = 'Hello there', int width = 1080, int height = 1080, String platform = 'x', double? frame}) async {
  final out = await renderCaptionedPhoto(greyPhoto(width, height),
      text: text, font: style.font.resolve(platform), platformId: platform, style: style, frameAspect: frame);
  return img.decodeJpg(out!.bytes)!;
}

/// What [painter] draws over a grey square.
Future<img.Image> _painted(CustomPainter painter) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..drawColor(const Color(0xFF777777), BlendMode.src);
  painter.paint(canvas, const Size(1080, 1080));
  final image = await recorder.endRecording().toImage(1080, 1080);
  final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  image.dispose();
  return img.Image.fromBytes(width: 1080, height: 1080, bytes: data.buffer, numChannels: 4);
}

int _shade(img.Image i, int x, int y) => i.getPixel(x, y).g.toInt();

/// The box around the pixels [test] holds for.
Rect _boxWhere(img.Image i, bool Function(num r, num g, num b) test) {
  var left = i.width, top = i.height, right = -1, bottom = -1;
  for (final p in i) {
    if (!test(p.r, p.g, p.b)) continue;
    if (p.x < left) left = p.x;
    if (p.x > right) right = p.x;
    if (p.y < top) top = p.y;
    if (p.y > bottom) bottom = p.y;
  }
  return Rect.fromLTRB(left.toDouble(), top.toDouble(), right + 1.0, bottom + 1.0);
}

bool _white(num r, num g, num b) => r > 215 && g > 215 && b > 215;
bool _red(num r, num g, num b) => r > 170 && g < 90 && b < 90;

void main() {
  setUpAll(loadFonts);

  group('the saved picture', () {
    testWidgets('black bar: edge to edge, see-through, the words centred on it, at every shape', (tester) async {
      await tester.runAsync(() async {
        for (final (platform, w, h) in [('x', 1080, 1080), ('x', 1600, 900), ('instagram', 1080, 1350), ('tiktok', 1080, 1920), ('instagram', 1080, 1920), ('x', 600, 800)]) {
          for (final text in ['Hello there', 'Two lines of words\nthe second one']) {
            final i = await _render(_bar, text: text, width: w, height: h, platform: platform);
            expect((i.width, i.height), (w, h));
            final dark = [for (var y = 0; y < h; y++) if (_shade(i, 0, y) < 80) y];
            expect(dark, isNotEmpty, reason: '$platform $w x $h');
            final top = dark.first, bottom = dark.last;
            expect(dark.length, bottom - top + 1, reason: 'one bar');
            for (final y in [top + 2, (top + bottom) ~/ 2, bottom - 2]) {
              for (final x in [0, 3, w - 4, w - 1]) {
                expect(_shade(i, x, y), closeTo(kPhotoGrey * 0.4, 6), reason: '60% black at $x, $y');
              }
            }
            expect(_shade(i, w ~/ 2, top - 4), closeTo(kPhotoGrey, 5), reason: 'the photo above it is untouched');
            expect(_shade(i, w ~/ 2, bottom + 4), closeTo(kPhotoGrey, 5));
            final words = _boxWhere(i, _white);
            expect(words.center.dx, closeTo(w / 2, w * 0.01), reason: '$platform $w x $h: centred');
            expect(words.top, greaterThan(top));
            expect(words.bottom, lessThan(bottom));
          }
        }
      });
    });

    testWidgets('moved by hand: the same height in every shape; never off the photo', (tester) async {
      await tester.runAsync(() async {
        for (final (platform, w, h) in [('x', 1080, 1080), ('x', 1600, 900), ('instagram', 1080, 1350), ('tiktok', 1080, 1920)]) {
          double middle(img.Image i) {
            final dark = [for (var y = 0; y < h; y++) if (_shade(i, 0, y) < 80) y];
            return (dark.first + dark.last + 1) / 2 / h;
          }

          expect(middle(await _render(_bar.copyWith(position: 0.3), width: w, height: h, platform: platform)), closeTo(0.3, 0.01), reason: '$platform $w x $h');
          for (final edge in [0.0, 1.0]) {
            final i = await _render(_bar.copyWith(position: edge), text: 'Agjpy', width: w, height: h, platform: platform);
            final dark = [for (var y = 0; y < h; y++) if (_shade(i, 0, y) < 80) y];
            expect(edge == 0 ? dark.first : dark.last, edge == 0 ? 0 : h - 1, reason: 'right at the edge');
            final words = _boxWhere(i, _white);
            expect(words.top, greaterThan(0));
            expect(words.bottom, lessThan(h));
          }
        }
      });
    });

    testWidgets('outline: around the letters in every style, never cut off, also at the edges', (tester) async {
      await tester.runAsync(() async {
        const outline = 0xFFFF0000;
        final plain = _boxWhere(await _render(_plain, text: 'HEH'), _white);
        final i = await _render(_plain.copyWith(outlineWidth: 12, outlineColor: outline), text: 'HEH');
        final red = _boxWhere(i, _red), white = _boxWhere(i, _white);
        expect(white.width, closeTo(plain.width, 4), reason: 'the letters keep their shape under it');
        expect(white.left - red.left, closeTo(12, 3), reason: 'as wide as it says');
        expect(red.bottom - white.bottom, closeTo(12, 3));

        for (final style in [
          _plain,
          const CaptionStyle(),
          _bar,
          _plain.copyWith(font: TextCardFont.arial, bold: true, shadow: true),
          const CaptionStyle(alignment: TextCardAlignment.left, padding: 0, lineSpacing: 0.9),
          const CaptionStyle(alignment: TextCardAlignment.distributed, background: CaptionBackground.none, padding: 0, textScale: 2.5),
        ]) {
          for (final at in [0.0, 0.5, 1.0]) {
            final s = style.copyWith(outlineWidth: CaptionStyle.maxOutlineWidth, outlineColor: outline, position: at);
            final i = await _render(s, text: 'ÅHÇgjy wide words fill the line');
            final red = _boxWhere(i, _red), white = _boxWhere(i, _white);
            for (final (side, room) in [
              ('left', white.left - red.left),
              ('right', red.right - white.right),
              ('top', white.top - red.top),
              ('bottom', red.bottom - white.bottom),
            ]) {
              expect(room, greaterThan(11), reason: '$side of ${jsonEncode(s.toJson())}');
            }
          }
        }

        // In a block above the photo too.
        final block = await _render(const CaptionStyle(placement: CaptionPlacement.blockAbove, background: CaptionBackground.none, outlineWidth: 12, outlineColor: outline),
            text: 'HEH', platform: 'instagram', frame: 4 / 5);
        expect(_boxWhere(block, _white).left - _boxWhere(block, _red).left, closeTo(12, 3));
      });
    });

    testWidgets('outline with a shadow: the shadow is drawn once, behind the outline, on photos and on cards', (tester) async {
      await tester.runAsync(() async {
        // A white outline: a second shadow, drawn with the letters, would grey it.
        // The painter's own pixels: a JPEG rings next to a white edge.
        const style = CaptionStyle(background: CaptionBackground.none, textScale: 2.5, textColor: 0xFFFF0000, outlineWidth: 16, outlineColor: 0xFFFFFFFF, shadow: true);
        final photo = await _painted(CaptionOverlayPainter(text: 'H', font: TextCardFont.original, style: style));
        final bare = await _painted(CaptionOverlayPainter(text: 'H', font: TextCardFont.original, style: style.copyWith(shadow: false)));
        final letters = _boxWhere(photo, _red);
        final y = letters.center.dy.round() + 35;
        for (final x in [letters.left.round() - 7, letters.right.round() + 6]) {
          expect(_shade(photo, x, y), greaterThan(245), reason: 'clean outline at $x');
        }
        for (final x in [letters.left.round() - 20, letters.right.round() + 19]) {
          expect(_shade(bare, x, y), kPhotoGrey);
          expect(_shade(photo, x, y), lessThan(kPhotoGrey - 12), reason: 'the shadow reaches past the outline');
        }

        final design = CardDesign(kind: CardKind.values.first, blocks: const [
          CardTextBlock(
              role: CardBlockRole.custom,
              text: 'H',
              size: 320,
              color: 0xFFFF0000,
              outlineWidth: 24,
              outlineColor: 0xFFFFFFFF,
              shadowBlur: 20,
              shadowColor: 0xFF000000,
              alignment: TextCardAlignment.center),
        ]);
        final card = await _painted(CardDesignPainter(design: design));
        final inCard = _boxWhere(card, _red);
        for (final x in [inCard.left.round() - 4, inCard.right.round() + 3]) {
          expect(_shade(card, x, inCard.center.dy.round() + 60), greaterThan(245), reason: 'card: clean outline at $x');
        }
      });
    });

    testWidgets('the editor and the previews show the saved picture, at every shape', (tester) async {
      tester.view.physicalSize = const Size(1200, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final services = (await tester.runAsync(() => AppServices.create(demo: true, storage: MemoryStorage())))!;
      const words = 'A longer line of words that has to break somewhere, the same on both';
      for (final (platform, w, h) in [('instagram', 1080, 1350), ('tiktok', 1080, 1920), ('x', 1080, 1080), ('x', 1600, 900), ('mastodon', 600, 800)]) {
        for (final style in [
          _bar.copyWith(position: 0.37),
          const CaptionStyle(outlineWidth: 9, outlineColor: 0xFFFF0000, shadow: true),
          const CaptionStyle(placement: CaptionPlacement.top, alignment: TextCardAlignment.left, background: CaptionBackground.translucentLight, textColor: 0xFF000000),
        ]) {
          final key = GlobalKey();
          // Small on screen, as in the editor on a phone.
          final width = 240.0, height = 240.0 * h / w;
          await tester.pumpWidget(ProviderScope(
            overrides: [servicesProvider.overrideWithValue(services)],
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Center(
                child: RepaintBoundary(
                  key: key,
                  child: SizedBox(
                    width: width,
                    height: height,
                    child: PhotoWithText(
                      platformId: platform,
                      file: MediaAttachment(id: 'm', path: 'm.jpg', mimeType: 'image/jpeg', sizeBytes: 1, width: w, height: h),
                      on: (style: style, words: words, own: true),
                    ),
                  ),
                ),
              ),
            ),
          ));
          await tester.pump(const Duration(milliseconds: 50));
          await tester.runAsync(() async {
            final saved = await _render(style, text: words, width: w, height: h, platform: platform);
            final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
            final image = await boundary.toImage(pixelRatio: w / width);
            final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
            final shown = img.Image.fromBytes(width: image.width, height: image.height, bytes: data.buffer, numChannels: 4);
            var off = 0, n = 0;
            for (var y = 0; y < h && y < image.height; y += 3) {
              for (var x = 0; x < w && x < image.width; x += 3) {
                n++;
                if ((_shade(shown, x, y) - _shade(saved, x, y)).abs() > 60) off++;
              }
            }
            expect(off / n, lessThan(0.003), reason: '$platform $w x $h ${jsonEncode(style.toJson())}: $off of $n pixels differ');
          });
        }
      }
      await finish(tester);
    });
  });

  group('what is kept', () {
    test('a 1.4.4 style reads the same and is written byte for byte as it was, so its copies are found again', () {
      const old = '{"placement":"bottom","textColor":4294967295,"background":"translucentDark","backgroundColor":4278190080,"opacity":0.65,'
          '"alignment":"center","font":"platform","bold":false,"shadow":false,"lineSpacing":1.22,"padding":30.0}';
      expect(jsonEncode(const CaptionStyle().toJson()), old);
      final read = CaptionStyle.fromJson(jsonDecode(old) as Map<String, dynamic>);
      expect(read, const CaptionStyle());
      expect((read.bar, read.position, read.outlineWidth), (false, null, 0.0));
    });

    test('the new choices survive a save; nonsense takes the default', () {
      const s = CaptionStyle(bar: true, position: 0.25, outlineWidth: 5, outlineColor: 0xFFFF0000);
      expect(CaptionStyle.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>), s);
      final odd = CaptionStyle.fromJson(const {'bar': 'yes', 'position': 7, 'outlineWidth': -3, 'outlineColor': 'red'});
      expect((odd.bar, odd.position, odd.outlineWidth, odd.outlineColor), (false, 1.0, 0.0, 0xFF000000));
      expect(PhotoText.tryParse('x'), isNull);
      expect(PhotoText.tryParse(const {'style': 3, 'words': 4}), const PhotoText());
    });

    test('a photo\'s text stays with it in a draft', () {
      const photo = MediaAttachment(id: 'a', path: '/a.jpg', mimeType: 'image/jpeg', sizeBytes: 3);
      const text = PhotoText(style: CaptionStyle(bar: true, position: 0.4), words: 'Mine 🎉');
      final back = composerDraftFromJson(composerDraftToJson(ComposerState(text: 'x', media: [withPhotoText(photo, text)])))!;
      expect(photoTextOf(back.media.single), text);
      expect(withPhotoText(back.media.single, null).renderParameters, isNull);
      expect(photoTextOf(MediaAttachment.fromJson({...back.media.single.toJson(), 'generated': true})), isNull, reason: 'a copy has none of its own');
    });
  });

  group('posting', () {
    final now = DateTime(2026, 12, 1);
    ConnectedAccount account(String platform) =>
        ConnectedAccount(id: 'acc-$platform', platformId: platform, tier: PlatformTier.handoff, displayName: platform, handle: '@$platform', createdAt: now);

    Future<(AppServices, List<MediaAttachment>)> start(WidgetTester tester, {int photos = 3}) async {
      final services = (await tester.runAsync(() => AppServices.create(demo: true, storage: MemoryStorage())))!;
      for (final p in ['instagram', 'tiktok', 'x', 'mastodon']) {
        await tester.runAsync(() => services.accounts.upsert(account(p)));
      }
      final media = <MediaAttachment>[];
      for (var i = 0; i < photos; i++) {
        media.add((await tester.runAsync(() => services.media.importBytes(greyPhoto(600, 700 + i), fileName: 'p$i.jpg')))!);
      }
      return (services, media);
    }

    Post post(List<MediaAttachment> media, List<String> platforms, {String text = 'The caption'}) => Post(
        id: 'p-text', text: text, media: media, targets: [for (final p in platforms) PostTarget(accountId: 'acc-$p')], createdAt: now, updatedAt: now);

    Future<Post> save(WidgetTester tester, AppServices s, Post p, {AppSettings settings = const AppSettings(), Map<String, bool> choices = const {}}) async =>
        (await tester.runAsync(() async => attachCaptionedPhotos(s, await attachFittedPhotos(s, p, settings), settings, choices: choices)))!;

    List<MediaAttachment> files(Post p, String platform) {
      final ids = p.targetFor('acc-$platform')!.overrides.mediaIds ?? [for (final m in p.media) if (!m.generated) m.id];
      return [for (final id in ids) p.media.singleWhere((m) => m.id == id)];
    }

    testWidgets('each photo gets its own words and style; on Instagram and TikTok by themselves, elsewhere when turned on', (tester) async {
      final (s, media) = await start(tester);
      final edited = [
        withPhotoText(media[0], const PhotoText(style: _bar, words: 'First')),
        withPhotoText(media[1], const PhotoText(style: _plain)),
        withPhotoText(media[2], const PhotoText(style: CaptionStyle(outlineWidth: 6), caption: true)),
      ];
      final p = post(edited, ['instagram', 'tiktok', 'x', 'mastodon']);
      final saved = await save(tester, s, p, choices: const {'x': true});
      for (final platform in ['instagram', 'tiktok', 'x']) {
        final f = files(saved, platform);
        expect([for (final m in f) isCaptionedCopy(m)], [true, false, true], reason: platform);
        expect([for (final m in f) m.derivedFrom ?? m.id], [for (final m in media) m.id], reason: '$platform: the order stays');
        expect(CaptionStyle.fromJson(Map<String, dynamic>.from(f.first.renderParameters!['style'] as Map)).bar, isTrue);
        expect(f[0].renderParameters!['textHash'], stableHash('First'));
        expect(f[2].renderParameters!['textHash'], stableHash('The caption'));
        final pixels = (await tester.runAsync(() async => img.decodeJpg(await s.media.read(f.first))))!;
        expect([for (var y = 0; y < pixels.height; y++) if (_shade(pixels, 0, y) < 80) y], isNotEmpty, reason: '$platform: the bar is on the file');
      }
      expect(files(saved, 'mastodon').any((m) => m.generated), isFalse, reason: 'not turned on there');

      // Saved again, and published later in the background: the very same files.
      expect(captionChoicesOfPost(saved, (id) => id.substring(4)), {'instagram': true, 'tiktok': true, 'x': true, 'mastodon': false});
      await tester.runAsync(() => s.posts.upsert(saved));
      await tester.runAsync(() => fitPhotosOfSavedPost(s, saved.id));
      final later = (await tester.runAsync(() => s.posts.get(saved.id)))!;
      for (final platform in ['instagram', 'tiktok', 'x', 'mastodon']) {
        expect([for (final m in files(later, platform)) m.id], [for (final m in files(saved, platform)) m.id], reason: platform);
      }
      expect(captionStyleOfPost(later), isNull, reason: 'a photo\'s own style is not the post\'s');
    });

    testWidgets('a post whose photos were not edited is as in 1.4.4: the caption on Instagram\'s first photo, nothing elsewhere', (tester) async {
      final (s, media) = await start(tester);
      final saved = await save(tester, s, post(media, ['instagram', 'x']),
          settings: const AppSettings(captionPhotoPlatforms: ['instagram']), choices: const {'x': true});
      expect([for (final m in files(saved, 'instagram')) isCaptionedCopy(m)], [true, false, false]);
      expect(files(saved, 'instagram').first.renderParameters!.containsKey(kPhotoTextCopy), isFalse);
      expect(files(saved, 'x').any((m) => m.generated), isFalse);
    });

    testWidgets('paragraphs linked to photos: a photo with the post\'s caption gets its own section', (tester) async {
      final (s, media) = await start(tester);
      final edited = [for (final m in media) withPhotoText(m, const PhotoText(style: _bar, caption: true))];
      final p = post(edited, ['instagram'], text: 'One.\n\nTwo.\n\nThree.')
          .copyWith(paragraphMedia: {0: [media[0].id], 1: [media[1].id], 2: [media[2].id]});
      final saved = await save(tester, s, p);
      expect([for (final m in files(saved, 'instagram')) m.renderParameters!['textHash']], [stableHash('One.'), stableHash('Two.'), stableHash('Three.')]);
    });

    testWidgets('a copy with text still meets the network\'s size limit', (tester) async {
      final (s, _) = await start(tester, photos: 0);
      // Noise hardly compresses: written anew at quality 92 it outgrows the limit.
      final noisy = img.noise(img.Image(width: 1400, height: 1400)..clear(img.ColorRgb8(120, 120, 120)), 90);
      final photo = (await tester.runAsync(() => s.media.importBytes(img.encodeJpg(noisy, quality: 60), fileName: 'noise.jpg')))!;
      final adapter = s.registry.byId('bluesky')!;
      final a = account('bluesky');
      await tester.runAsync(() => s.accounts.upsert(a));
      final limit = adapter.photoFit(a, const PostVariant(text: 'x'))!.maxBytes!;
      final p = post([withPhotoText(photo, const PhotoText(style: _bar, words: 'On it'))], ['bluesky']);
      final saved = await save(tester, s, p, choices: const {'bluesky': true});
      final file = files(saved, 'bluesky').single;
      expect(isCaptionedCopy(file), isTrue);
      expect(file.sizeBytes, lessThanOrEqualTo(limit));
    });
  });
}