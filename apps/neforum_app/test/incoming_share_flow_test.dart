// What happens to a share when a post is already open in the composer.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neforum_app/platform/incoming_share.dart';
import 'package:neforum_app/platform/storage.dart';
import 'package:neforum_app/state/composer.dart';
import 'package:neforum_app/state/incoming_share.dart';
import 'package:neforum_app/state/providers.dart';
import 'package:neforum_app/state/services.dart';
import 'package:neforum_app/ui/root.dart';
import 'package:neforum_core/neforum_core.dart' hide Visibility;

import 'photo_editor_support.dart' show loadFonts;

class _MemoryStorage implements AppStorage {
  final Map<String, Object> _json = {'settings.json': <String, Object>{'themeMode': 'light'}};
  @override
  String? get dataDir => null;
  @override
  Future<Map<String, dynamic>?> readJson(String name) async => _json[name] as Map<String, dynamic>?;
  @override
  Future<void> writeJson(String name, Object data) async => _json[name] = data;
  @override
  Future<String> saveMedia(String id, String extension, Uint8List bytes) async => 'mem://$id.$extension';
  @override
  Future<Uint8List> readMedia(String path) async => Uint8List(0);
  @override
  Future<void> deleteMedia(String path) async {}
  @override
  Future<int> mediaBytes() async => 0;
  @override
  Widget image(String path, {BoxFit fit = BoxFit.cover, double? width, double? height, int? cacheWidth}) => SizedBox(width: width, height: height);
}

void main() {
  // The test font's square letters are far wider than the app's own.
  setUpAll(loadFonts);

  Future<ProviderContainer> start(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final services = (await tester.runAsync(() => AppServices.create(demo: true, storage: _MemoryStorage())))!;
    await tester.pumpWidget(ProviderScope(overrides: [servicesProvider.overrideWithValue(services)], child: const NeforumApp()));
    await tester.pump(const Duration(seconds: 1));
    final c = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
    c.read(composerProvider.notifier).reset();
    return c;
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> share(WidgetTester tester, ProviderContainer c, String text) async {
    c.read(incomingShareProvider.notifier).enqueue(IncomingShare(text: text));
    await settle(tester);
  }

  Future<void> stop(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 10));
  }

  testWidgets('an empty composer takes the share without a question', (tester) async {
    final c = await start(tester);
    await share(tester, c, 'Shared words');
    expect(c.read(composerProvider).text, 'Shared words');
    await share(tester, c, 'https://example.com is a site');
    await tester.tap(find.text('Add to this post'));
    await settle(tester);
    expect(c.read(composerProvider).text, 'Shared words\n\nhttps://example.com is a site');
    expect(c.read(incomingShareProvider).queue, isEmpty);
    await stop(tester);
  });

  testWidgets('starting a new post keeps the old one as a draft', (tester) async {
    final c = await start(tester);
    c.read(composerProvider.notifier).setText('Half written');
    await share(tester, c, 'Shared words');
    await tester.tap(find.text('Start a new post'));
    // Saving the draft draws its cards, in real time: slower on a busy computer.
    for (var i = 0; i < 100 && c.read(composerProvider).text != 'Shared words'; i++) {
      await settle(tester);
    }
    expect(c.read(composerProvider).text, 'Shared words');
    expect(c.read(draftPostsProvider).map((p) => p.text), contains('Half written'));
    await stop(tester);
  });

  testWidgets('a share never takes an open scheduled post off the schedule', (tester) async {
    final c = await start(tester);
    final post = c.read(scheduledPostsProvider).first;
    c.read(composerProvider.notifier).load(post);
    await share(tester, c, 'Shared words');
    expect(find.text('Start a new post'), findsNothing);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(c.read(composerProvider).text, post.text);
    expect(c.read(postByIdProvider(post.id))?.status, PostStatus.scheduled);
    expect(c.read(incomingShareProvider).queue, isEmpty);
    await stop(tester);
  });
}
