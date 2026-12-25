import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neforum_app/platform/storage.dart';
import 'package:neforum_app/state/composer.dart';
import 'package:neforum_app/state/providers.dart';
import 'package:neforum_app/state/services.dart';
import 'package:neforum_app/ui/compose/caption_editor_sheet.dart';

class _MemoryStorage implements AppStorage {
  final Map<String, Object> _json = {};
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
  Widget image(String path, {BoxFit fit = BoxFit.cover, double? width, double? height, int? cacheWidth}) => const SizedBox();
}

void main() {
  group('previewDecodeWidth', () {
    const box = Size(300, 400);

    // Each is rounded up to a step of 64.
    test('covers the frame without going under its height', () {
      // A 3:2 photo cut to a 300x400 frame is drawn 600 wide: 1200 pixels.
      expect(previewDecodeWidth(box, 1.5, BoxFit.cover, 2), 1216);
      // A tall one is drawn as wide as the frame: 600.
      expect(previewDecodeWidth(box, 0.5, BoxFit.cover, 2), 640);
    });

    test('shown whole it needs only what fits', () {
      expect(previewDecodeWidth(box, 1.5, BoxFit.contain, 2), 640);
      expect(previewDecodeWidth(box, 0.5, BoxFit.contain, 2), 448);
    });

    test('a box still being sized keeps the same width', () {
      expect(previewDecodeWidth(const Size(301, 400), 0.5, BoxFit.cover, 2), previewDecodeWidth(box, 0.5, BoxFit.cover, 2));
    });

    test('unknown shape or size: decoded whole', () {
      expect(previewDecodeWidth(box, null, BoxFit.cover, 2), isNull);
      expect(previewDecodeWidth(const Size(300, double.infinity), 1, BoxFit.cover, 2), isNull);
    });
  });

  // How long one key typed costs, for a run by hand:
  // NEFORUM_BENCH=1 flutter test test/preview_speed_test.dart
  test('time per key typed', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final services = await AppServices.create(demo: true, storage: _MemoryStorage());
    final c = ProviderContainer(overrides: [servicesProvider.overrideWithValue(services)]);
    addTearDown(c.dispose);
    c.listen(accountListProvider, (_, _) {});
    for (var i = 0; i < 100 && c.read(accountListProvider).isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(c.read(accountListProvider), isNotEmpty);
    c.listen(composerPreviewsProvider, (_, _) {});
    final notifier = c.read(composerProvider.notifier)..selectAccounts(c.read(accountListProvider).map((a) => a.id));
    final words = 'Lots of words here #launch https://example.org. ' * 20;
    final times = <int>[];
    for (var i = 0; i < 400; i++) {
      notifier.setText('$words$i');
      final w = Stopwatch()..start();
      c.read(composerPreviewsProvider);
      times.add(w.elapsedMicroseconds);
    }
    final late_ = times.sublist(200)..sort();
    debugPrint('BENCH accounts=${c.read(composerPreviewsProvider).length} median=${late_[100]}us p95=${late_[190]}us');
  }, skip: Platform.environment['NEFORUM_BENCH'] == null ? 'a measurement, not a check' : false);
}
