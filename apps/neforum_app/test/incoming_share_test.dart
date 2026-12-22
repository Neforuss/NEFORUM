import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neforum_app/platform/incoming_share.dart';
import 'package:neforum_app/platform/media_files.dart';
import 'package:path/path.dart' as p;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('incoming share parses text and files', () {
    final share = IncomingShare.fromMap({
      'text': 'https://example.com/a',
      'files': [
        {
          'path': '/private/incoming/a.jpg',
          'mimeType': 'image/jpeg',
          'fileName': 'a.jpg',
        },
      ],
      'skippedFiles': ['old.mov'],
    });

    expect(share.text, 'https://example.com/a');
    expect(share.files, hasLength(1));
    expect(share.files.single.path, '/private/incoming/a.jpg');
    expect(share.skippedFiles, ['old.mov']);
  });

  group('on Android', () {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    late List<Map<String, Object?>> waiting;
    setUp(() {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      waiting = [];
      messenger.setMockMethodCallHandler(
        IncomingShareChannel.channel,
        (call) async => call.method == 'takePending' && waiting.isNotEmpty ? waiting.removeAt(0) : null,
      );
    });
    tearDown(() {
      messenger.setMockMethodCallHandler(IncomingShareChannel.channel, null);
      debugDefaultTargetPlatformOverride = null;
    });

    Future<void> androidSays(String method) => messenger.handlePlatformMessage(
          IncomingShareChannel.channel.name,
          const StandardMethodCodec().encodeMethodCall(MethodCall(method)),
          (_) {},
        );

    test('every waiting share is taken, once, also when "available" was sent as well', () async {
      waiting.addAll([
        {'text': 'one'},
        {'text': 'two'},
      ]);
      final heard = <String?>[];
      final sub = IncomingShareChannel.incoming.listen((s) => heard.add(s.text));
      expect((await IncomingShareChannel.takePending()).map((s) => s.text), ['one', 'two']);
      await androidSays('available');
      await pumpEventQueue();
      expect(heard, isEmpty);

      waiting.add({'text': 'three'});
      await androidSays('available');
      await pumpEventQueue();
      expect(heard, ['three']);
      await sub.cancel();
    });
  });

  test('a received file is moved into the media folder, leaving no copy behind', () async {
    final dir = await Directory.systemTemp.createTemp('neforum-share');
    addTearDown(() => dir.delete(recursive: true));
    final source = File(p.join(dir.path, 'incoming', 'a.mp4'));
    await source.create(recursive: true);
    await source.writeAsBytes([1, 2, 3]);
    final moved = await copyNativeMediaFile(source.path, dir.path, 'id1', 'mp4');
    expect(await File(moved!).readAsBytes(), [1, 2, 3]);
    expect(await source.exists(), isFalse);
  });
}
