// The photo editor (1.5): where its button is, every photo of the post in it,
// the text moved by hand and by keys, style to all photos, Undo, the networks
// the text goes on, and its layouts.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neforum_app/media/caption_overlay.dart';
import 'package:neforum_app/media/caption_style.dart';
import 'package:neforum_app/media/photo_text.dart';
import 'package:neforum_app/state/captioned_photos.dart';
import 'package:neforum_app/state/composer.dart';
import 'package:neforum_app/state/providers.dart';
import 'package:neforum_app/state/services.dart';
import 'package:neforum_app/theme/tokens.dart';
import 'package:neforum_app/ui/compose/caption_editor_sheet.dart';
import 'package:neforum_app/ui/compose/photo_editor.dart';
import 'package:neforum_app/ui/compose/photo_with_text.dart';
import 'package:neforum_app/ui/compose/preview_card.dart';
import 'package:neforum_app/ui/router.dart';
import 'package:neforum_core/neforum_core.dart' hide Visibility;

import 'photo_editor_support.dart';

const _video = MediaAttachment(id: 'v', path: 'mem://v.mp4', mimeType: 'video/mp4', sizeBytes: 9, width: 1080, height: 1920, durationMs: 4000);

void main() {
  setUpAll(loadFonts);

  /// The composer with [photos] photos (600 x 750, so every network takes them
  /// as they are) for [platforms], and the caption 'The caption'.
  Future<(AppServices, ProviderContainer, List<MediaAttachment>)> compose(WidgetTester tester,
      {int photos = 3, List<String> platforms = const ['x'], Size size = const Size(1440, 900), List<String> remembered = const [], List<ConnectedAccount> accounts = const []}) async {
    final (s, c) = await bootApp(tester, size: size, accounts: accounts);
    c.read(settingsProvider.notifier).update((x) => x.copyWith(captionPhotoPlatforms: remembered, fillFramePlatforms: const []));
    c.read(routerProvider).go('/compose');
    await settle(tester);
    final media = [
      for (var i = 0; i < photos; i++) (await tester.runAsync(() => s.media.importBytes(greyPhoto(600, 750), fileName: 'p$i.jpg')))!,
    ];
    final connected = c.read(accountListProvider);
    c.read(composerProvider.notifier)
      ..selectAccounts([for (final p in platforms) connected.firstWhere((a) => a.platformId == p).id])
      ..prefill('The caption')
      ..addMedia(media);
    await settle(tester);
    return (s, c, media);
  }

  Future<void> open(WidgetTester tester) async {
    await tester.ensureVisible(find.byKey(const Key('edit-photos')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('edit-photos')));
    await settle(tester);
    expect(find.byType(PhotoEditor), findsOneWidget);
  }

  Future<void> tap(WidgetTester tester, String key) async {
    // A field just typed in first scrolls to its cursor.
    await tester.pump(const Duration(milliseconds: 300));
    await Scrollable.ensureVisible(tester.element(find.byKey(Key(key))), alignment: 0.5);
    await tester.pump();
    await tester.tap(find.byKey(Key(key)));
    await tester.pump(const Duration(milliseconds: 300));
  }

  PhotoText? textOf(ProviderContainer c, MediaAttachment m) => photoTextOf(c.read(composerProvider).media.firstWhere((x) => x.id == m.id));

  PhotoWithText large(WidgetTester tester) => tester.widget(find.byKey(const Key('photo-large')));

  testWidgets('the button is under the photos, and not there for only videos', (tester) async {
    final (_, c, media) = await compose(tester, photos: 1);
    expect(find.text('Edit photos'), findsOneWidget);
    final n = c.read(composerProvider.notifier)..removeMedia(media.single.id);
    n.addMedia([_video]);
    await settle(tester);
    expect(c.read(composerProvider).media.single.isVideo, isTrue);
    expect(find.text('Edit photos'), findsNothing);
    n.addMedia(media);
    await settle(tester);
    await open(tester);
    expect(find.byKey(const Key('photo-count')), findsNothing, reason: 'the video is not in the editor');
    await finish(tester);
  });

  testWidgets('every photo: next and previous by click, keys, swipe and the strip, each with its own words', (tester) async {
    final (_, c, media) = await compose(tester);
    await open(tester);
    expect(find.text('Text on this photo'), findsOneWidget);
    expect(find.text('1 of 3'), findsOneWidget);
    for (final m in media) {
      expect(find.byKey(Key('photo-thumb-${m.id}')), findsOneWidget);
    }
    await tester.enterText(find.byKey(const Key('photo-text')), 'One 🎉');
    await tester.pump();
    expect(large(tester).on?.words, 'One 🎉');

    await tap(tester, 'photo-next');
    expect(find.text('2 of 3'), findsOneWidget);
    expect(large(tester).on, isNull);
    expect(tester.widget<TextField>(find.byKey(const Key('photo-text'))).controller!.text, isEmpty);
    await tester.enterText(find.byKey(const Key('photo-text')), 'Two');
    // Arrows in the field move its cursor, not the photo.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(find.text('2 of 3'), findsOneWidget);

    await tester.tap(find.byKey(const Key('photo-stage')));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('3 of 3'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('2 of 3'), findsOneWidget);
    await tester.drag(find.byKey(const Key('photo-stage')), const Offset(150, 0));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('1 of 3'), findsOneWidget);
    expect(large(tester).on?.words, 'One 🎉');
    await tap(tester, 'photo-thumb-${media[2].id}');
    expect(find.text('3 of 3'), findsOneWidget);

    expect([for (final m in media) textOf(c, m)?.words], ['One 🎉', 'Two', '']);
    // The first words on a photo turned on the only network there is.
    expect(c.read(composerProvider).captionOnPhoto, {'x': true});
    // The composer's own preview of that network has them too.
    await tester.tap(find.text('Done'));
    await settle(tester);
    final previewed = tester.widgetList<PhotoWithText>(find.descendant(of: find.byType(PreviewCard), matching: find.byType(PhotoWithText)));
    expect([for (final w in previewed) w.on?.words], ['One 🎉', 'Two']);
    await finish(tester);
  });

  testWidgets('black bar: dragged on the photo with soft stops, moved by keys, taken back by Undo', (tester) async {
    final (_, c, media) = await compose(tester, photos: 1);
    await open(tester);
    await tester.enterText(find.byKey(const Key('photo-text')), 'On the bar');
    await tap(tester, 'photo-behind-bar');
    CaptionStyle style() => textOf(c, media.single)!.style;
    expect((style().bar, style().textColor, style().position), (true, 0xFFFFFFFF, null));

    final stage = find.byKey(const Key('photo-stage'));
    final height = tester.getSize(stage).height;
    double stop(CaptionPlacement p) {
      final l = CaptionOverlayLayout.measure(words: 'On the bar', style: style(), font: style().font.resolve('x'), size: const Size(1080, 1350));
      final at = l.stops[p]!;
      l.dispose();
      return at;
    }

    // Shown while it moves, in the composer once it is let go.
    final bottom = stop(CaptionPlacement.bottom);
    var g = await tester.startGesture(tester.getCenter(stage));
    await g.moveBy(Offset(0, -height * 0.1));
    await g.moveBy(Offset(0, -height * 0.1));
    await tester.pump();
    expect(large(tester).on!.style.position, closeTo(bottom - 0.2, 0.01), reason: 'follows the finger');
    expect(style().position, isNull);
    await g.up();
    await tester.pump(const Duration(milliseconds: 300));
    final dragged = style().position!;
    expect(dragged, closeTo(bottom - 0.2, 0.01));

    // Close to the middle it settles there.
    g = await tester.startGesture(tester.getCenter(stage));
    await g.moveBy(Offset(0, (0.5 + 0.015 - dragged) * height / 2));
    await g.moveBy(Offset(0, (0.5 + 0.015 - dragged) * height / 2));
    await g.up();
    await tester.pump(const Duration(milliseconds: 300));
    expect((style().placement, style().position), (CaptionPlacement.middle, null));

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(style().position, closeTo(0.46, 0.005));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect((style().placement, style().position), (CaptionPlacement.middle, null));

    await tap(tester, 'photo-undo');
    expect((style().placement, style().position), (CaptionPlacement.middle, null), reason: 'the keys were one step');
    await tap(tester, 'photo-undo');
    expect(style().position, dragged);
    // By keyboard as well.
    await tester.tap(stage);
    await tester.pump();
    for (var i = 0; i < 2; i++) {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    }
    await tester.pump();
    expect((style().bar, textOf(c, media.single)!.words), (false, 'On the bar'));
    await finish(tester);
  });

  testWidgets('Apply to all photos copies the style and leaves the words; one Undo takes it back', (tester) async {
    final (_, c, media) = await compose(tester);
    await open(tester);
    await tester.enterText(find.byKey(const Key('photo-text')), 'One');
    await tap(tester, 'photo-next');
    await tester.enterText(find.byKey(const Key('photo-text')), 'Two');
    await tap(tester, 'photo-behind-bar');
    await tap(tester, 'photo-outline');
    final style = textOf(c, media[1])!.style;
    expect((style.bar, style.outlineWidth), (true, 6.0));
    expect(textOf(c, media[0])!.style.bar, isFalse);

    await tap(tester, 'photo-apply-all');
    expect(find.text('Applied to all photos'), findsOneWidget);
    expect([for (final m in media) textOf(c, m)!.style], [style, style, style]);
    expect([for (final m in media) textOf(c, m)!.words], ['One', 'Two', '']);
    await tap(tester, 'photo-undo');
    expect([for (final m in media) textOf(c, m)!.style.bar], [false, true, false]);
    await finish(tester);
  });

  testWidgets('the automatic caption becomes the photo\'s own on the first change, and comes back with Undo', (tester) async {
    final (_, c, media) = await compose(tester, platforms: ['instagram', 'tiktok', 'x'], remembered: ['instagram']);
    await open(tester);
    expect(large(tester).on?.words, 'The caption', reason: 'as Instagram gets it now');
    FilterChip chip(String key) => tester.widget(find.byKey(Key(key)));
    expect(chip('photo-use-caption').selected, isTrue);
    expect([for (final p in ['instagram', 'tiktok', 'x']) chip('photo-on-$p').selected], [true, false, false]);

    await tap(tester, 'photo-behind-bar');
    expect(textOf(c, media[0]), isA<PhotoText>().having((t) => t.caption, 'caption', isTrue).having((t) => t.style.bar, 'bar', isTrue));
    expect([for (final p in ['instagram', 'tiktok', 'x']) chip('photo-on-$p').selected], [true, false, false], reason: 'the networks stay as they were');
    expect(c.read(composerProvider).captionStyle, isNull, reason: 'the post\'s own style is for the automatic caption');

    // Another caption: the photo follows it.
    c.read(composerProvider.notifier).setText('A new caption');
    await tester.pump();
    expect(large(tester).on?.words, 'A new caption');
    // Its own words take its place; the switch brings it back.
    await tester.enterText(find.byKey(const Key('photo-text')), 'Mine');
    await tester.pump();
    expect((large(tester).on?.words, chip('photo-use-caption').selected), ('Mine', false));
    await tap(tester, 'photo-use-caption');
    expect(large(tester).on?.words, 'A new caption');

    await tap(tester, 'photo-on-x');
    expect(c.read(composerProvider).captionOnPhoto['x'], isTrue);
    expect(c.read(settingsProvider).captionPhotoPlatforms, ['instagram'], reason: 'the default stays');
    for (var i = 0; i < 4; i++) {
      await tap(tester, 'photo-undo');
    }
    expect(hasPhotoTexts(c.read(composerProvider).media), isFalse);
    expect(large(tester).on?.own, isFalse);
    await finish(tester);
  });

  testWidgets('no network on: it says the text is not posted; photos too go without', (tester) async {
    final (_, c, media) = await compose(tester, photos: 1);
    await open(tester);
    await tester.enterText(find.byKey(const Key('photo-text')), 'Words');
    await tester.pump();
    expect(find.textContaining('is not posted'), findsNothing);
    await tap(tester, 'photo-on-x');
    expect(find.textContaining('is not posted'), findsOneWidget);
    expect(c.read(composerPreviewsProvider).single.issues.map((i) => i.code), contains('media.photo_text_off'));
    final saved = (await tester.runAsync(() => c.read(postActionsProvider).saveDraft()))!;
    expect(saved.media.where(isCaptionedCopy), isEmpty);
    expect(photoTextOf(saved.media.single)?.words, 'Words', reason: 'kept, to turn on later');
    expect(saved.media.single.id, media.single.id);
    await finish(tester);
  });

  testWidgets('saved, opened again and changed: the text is still editable and the file follows', (tester) async {
    final (_, c, media) = await compose(tester, photos: 2);
    await open(tester);
    await tester.enterText(find.byKey(const Key('photo-text')), 'Before');
    await tester.tap(find.text('Done'));
    await settle(tester);
    final saved = (await tester.runAsync(() => c.read(postActionsProvider).saveDraft()))!;
    final copy = saved.media.singleWhere(isCaptionedCopy);
    expect((copy.derivedFrom, copy.width, copy.height), (media[0].id, 600, 750));

    c.read(composerProvider.notifier).load(saved);
    await settle(tester);
    expect(c.read(composerProvider).captionOnPhoto, {'x': true});
    await open(tester);
    expect(tester.widget<TextField>(find.byKey(const Key('photo-text'))).controller!.text, 'Before');
    await tester.enterText(find.byKey(const Key('photo-text')), 'After');
    await tester.pump();
    final again = (await tester.runAsync(() => c.read(postActionsProvider).saveDraft()))!;
    expect(again.media.singleWhere(isCaptionedCopy).renderParameters!['textHash'], stableHash('After'));
    await finish(tester);
  });

  testWidgets('a video keeps its caption block, and the text on the photos never touches it', (tester) async {
    final (_, c, _) = await compose(tester, photos: 0, platforms: ['tiktok']);
    c.read(composerProvider.notifier).addMedia([_video]);
    await settle(tester);
    expect(find.byKey(const Key('edit-photos')), findsNothing);
    showCaptionEditorSheet(tester.element(find.byType(Scaffold).first), platformId: 'tiktok');
    await settle(tester);
    expect(find.byKey(const Key('caption-placement-blockAbove')), findsOneWidget);
    expect(find.byKey(const Key('photo-outline')), findsNothing);
    await finish(tester);
  });

  testWidgets('the photo stays in view: controls beside it on a computer, below it on a phone, also with the keyboard up', (tester) async {
    for (final (size, beside) in [
      (const Size(1440, 900), true),
      (const Size(820, 1180), true),
      (const Size(390, 844), false),
      (const Size(360, 640), false),
    ]) {
      final (_, _, _) = await compose(tester, size: size, platforms: ['instagram', 'tiktok', 'x']);
      showPhotoEditor(tester.element(find.byKey(const Key('edit-photos'))));
      await settle(tester);
      expect(tester.takeException(), isNull, reason: '$size');
      final field = find.byKey(const Key('photo-text')), photo = find.byKey(const Key('photo-large'));
      if (beside) {
        expect(tester.getTopLeft(field).dx, greaterThan(tester.getTopRight(photo).dx), reason: '$size');
      } else {
        expect(tester.getTopLeft(field).dy, greaterThan(tester.getBottomLeft(photo).dy), reason: '$size');
      }
      await tester.enterText(field, 'Words');
      await tester.pump();
      final before = tester.getRect(photo);
      await tester.ensureVisible(find.byKey(const Key('photo-apply-all')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getRect(photo), before, reason: '$size: the controls scroll, the photo does not');
      await tap(tester, 'photo-outline');
      expect(tester.takeException(), isNull, reason: '$size');
      if (!beside) {
        tester.view.viewInsets = const FakeViewPadding(bottom: 280);
        await settle(tester);
        expect(tester.takeException(), isNull, reason: '$size with the keyboard');
        expect(tester.getSize(photo).height, greaterThan(80));
        expect(tester.getBottomLeft(photo).dy, lessThan(size.height - 280));
        tester.view.resetViewInsets();
      }
      await finish(tester);
    }
  });

  // The saved files already have their text; the open draft's belongs to another post.
  testWidgets('a saved post\'s preview never gets the text of the open draft', (tester) async {
    const platforms = ['x', 'telegram', 'reddit', 'wordpress'];
    // The demo has no blog.
    final blog = ConnectedAccount(id: 'blog', platformId: 'wordpress', tier: PlatformTier.openApi, displayName: 'Blog', createdAt: DateTime.now());
    final (_, c, media) = await compose(tester, photos: 2, platforms: platforms, accounts: [blog]);
    c.read(composerProvider.notifier).setPhotoTexts(
      {for (final m in media) m.id: const PhotoText(words: 'On the photo')},
      networks: {for (final p in platforms) p: true},
    );
    await settle(tester);
    final previews = c.read(composerPreviewsProvider);
    expect({for (final p in previews) p.descriptor.id}, platforms.toSet());
    final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
    for (final p in previews) {
      Future<int> photosWithText(Widget card) async {
        navigator.push(MaterialPageRoute<void>(builder: (_) => Material(child: SingleChildScrollView(child: card))));
        await settle(tester);
        final n = tester.widgetList(find.descendant(of: find.byWidget(card), matching: find.byType(PhotoWithText))).length;
        navigator.pop();
        await settle(tester);
        return n;
      }

      expect(await photosWithText(PreviewCard(preview: p, onCustomize: () {})), greaterThan(0), reason: '${p.descriptor.id} in the composer');
      expect(await photosWithText(SavedPreviewCard(preview: p)), 0, reason: '${p.descriptor.id} saved');
    }
    await finish(tester);
  });

  testWidgets('photos are decoded at the size they are shown at', (tester) async {
    late int? small, wide, whole;
    await tester.pumpWidget(MediaQuery(
      data: const MediaQueryData(devicePixelRatio: 2),
      child: Builder(builder: (context) {
        small = decodeWidthFor(context, 1, const Size(56, 56), BoxFit.cover);
        wide = decodeWidthFor(context, 16 / 9, const Size(90, 90), BoxFit.cover);
        whole = decodeWidthFor(context, 16 / 9, const Size(90, 90), BoxFit.contain);
        return const SizedBox.shrink();
      }),
    ));
    expect((small, wide, whole), (128, 320, 192));
  });

  testWidgets('light and dark, reduced motion', (tester) async {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final (_, c, media) = await compose(tester);
      c.read(settingsProvider.notifier).update((x) => x.copyWith(themeMode: mode));
      await settle(tester);
      await open(tester);
      expect(tester.element(find.byType(PhotoEditor)).reduceMotion, isTrue);
      await tap(tester, 'photo-thumb-${media[2].id}');
      expect(find.text('3 of 3'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await finish(tester);
    }
  });
}
