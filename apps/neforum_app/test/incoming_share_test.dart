import 'package:flutter_test/flutter_test.dart';
import 'package:neforum_app/platform/incoming_share.dart';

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

  test('incoming share mock channel returns one pending share', () async {
    final binding = TestDefaultBinaryMessengerBinding.instance;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      IncomingShareChannel.channel,
      (call) async {
        if (call.method == 'takePending') {
          return {
            'text': 'Shared words',
            'files': [
              {
                'path': '/private/incoming/a.mp4',
                'mimeType': 'video/mp4',
                'fileName': 'a.mp4',
              },
            ],
          };
        }
        return null;
      },
    );

    final share = await IncomingShareChannel.takePending();
    expect(share?.text, 'Shared words');
    expect(share?.files.single.mimeType, 'video/mp4');
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      IncomingShareChannel.channel,
      null,
    );
  });
}
