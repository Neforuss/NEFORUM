import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neforum_app/platform/clipboard_media.dart';
import 'package:neforum_app/widgets/edit_menu.dart';

/// What iOS was asked to show, newest last: the types (or titles) of the
/// menu's items.
final List<List<String>> _menus = [];

/// The text on the clipboard; empty for none, as with a copied photo.
String _clipboard = '';

/// How long the phone takes to say whether there is text.
Duration _answerAfter = Duration.zero;

Future<void> _pump(WidgetTester tester, {EditableTextContextMenuBuilder? menu, bool readOnly = false, bool obscureText = false, bool system = true}) async {
  tester.platformDispatcher.supportsShowingSystemContextMenu = system;
  addTearDown(tester.platformDispatcher.resetSupportsShowingSystemContextMenu);
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    switch (call.method) {
      case 'Clipboard.hasStrings':
        final has = _clipboard.isNotEmpty;
        if (_answerAfter > Duration.zero) await Future<void>.delayed(_answerAfter);
        return {'value': has};
      case 'LiveText.isLiveTextInputAvailable':
        return true;
      case 'ContextMenu.showSystemContextMenu':
        final items = (call.arguments as Map)['items'] as List;
        _menus.add([for (final i in items) '${(i as Map)['title'] ?? i['type']}']);
    }
    return null;
  });
  addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
  final field = menu == null
      ? TextField(autofocus: true, readOnly: readOnly, obscureText: obscureText)
      : TextField(autofocus: true, readOnly: readOnly, obscureText: obscureText, contextMenuBuilder: menu);
  await tester.pumpWidget(MaterialApp(
    // Above the Navigator, so the menu's overlay sees it too.
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(supportsShowingSystemContextMenu: system),
      child: child!,
    ),
    home: Scaffold(body: Center(child: field)),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    _menus.clear();
    _clipboard = '';
    _answerAfter = Duration.zero;
  });

  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);
  final phones = TargetPlatformVariant({TargetPlatform.iOS, TargetPlatform.android});

  group('the bug: the menu Flutter builds by itself', () {
    // If one of these starts to fail, Flutter fixed it and nfEditMenu may be
    // able to go.
    testWidgets('has no Paste after a photo was copied', (tester) async {
      await _pump(tester);
      await tester.longPress(find.byType(TextField));
      await tester.pumpAndSettle();
      debugPrint('PHOTO: $_menus');
      expect(_menus.last, ['captureTextFromCamera']);
    }, variant: ios);

    testWidgets('has no Paste for copied text while the phone has not answered yet', (tester) async {
      _answerAfter = const Duration(milliseconds: 80);
      await _pump(tester);
      _clipboard = 'copied elsewhere in the app';
      await tester.longPress(find.byType(TextField));
      await tester.pump(const Duration(milliseconds: 20));
      debugPrint('SLOW first: $_menus');
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      debugPrint('SLOW later: $_menus');
      expect(_menus.last, ['captureTextFromCamera']);
    }, variant: ios);
  });
  testWidgets('nfEditMenu offers Paste at once, whatever Flutter thinks is on the clipboard', (tester) async {
    await _pump(tester, menu: nfEditMenu);
    _clipboard = 'copied elsewhere in the app';
    await tester.longPress(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(_menus, isNotEmpty);
    for (final menu in _menus) {
      expect(menu.where((i) => i == 'paste'), hasLength(1));
    }
  }, variant: ios);

  testWidgets('obscured fields offer Paste with a photo-only clipboard and hide Copy and Cut', (tester) async {
    await _pump(tester, menu: nfEditMenu, obscureText: true, system: false);
    await tester.longPress(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(find.text('Paste'), findsOneWidget);
    expect(find.text('Copy'), findsNothing);
    expect(find.text('Cut'), findsNothing);
  }, variant: phones);

  testWidgets('a copied photo still leaves Paste and Paste photo, next to each other', (tester) async {
    await _pump(tester, menu: nfEditMenuWithPhoto(() {}));
    await tester.longPress(find.byType(TextField));
    await tester.pumpAndSettle();
    final menu = _menus.last;
    expect(menu, containsAllInOrder(['paste', pastePhotoLabel]));
    expect(menu.indexOf(pastePhotoLabel), menu.indexOf('paste') + 1);
  }, variant: ios);

  testWidgets('without the system menu (older iOS, Android) both are there and Paste photo runs', (tester) async {
    var pasted = 0;
    await _pump(tester, menu: nfEditMenuWithPhoto(() => pasted++), system: false);
    await tester.longPress(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(find.text('Paste'), findsOneWidget);
    await tester.tap(find.text(pastePhotoLabel));
    await tester.pumpAndSettle();
    expect(pasted, 1);
    expect(find.text(pastePhotoLabel), findsNothing);
  }, variant: phones);

  testWidgets('a field that cannot be edited offers no Paste', (tester) async {
    await _pump(tester, menu: nfEditMenuWithPhoto(() {}), readOnly: true, system: false);
    await tester.longPress(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(find.text('Paste'), findsNothing);
    expect(find.text(pastePhotoLabel), findsNothing);
  }, variant: phones);

  group('reading copied photos on a phone', () {
    const channel = MethodChannel('neforum/clipboard');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    tearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      debugDefaultTargetPlatformOverride = null;
    });

    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      test('$platform: every photo, in its own format', () async {
        debugDefaultTargetPlatformOverride = platform;
        messenger.setMockMethodCallHandler(channel, (call) async => {
              'photos': [
                {'bytes': Uint8List.fromList([1]), 'mime': 'image/jpeg'},
                {'bytes': Uint8List(0), 'mime': 'image/png'},
                {'bytes': Uint8List.fromList([2]), 'mime': 'image/gif'},
              ],
            });
        final pasted = await ClipboardMedia.readImage();
        expect([for (final p in pasted!.photos) (p.bytes.single, p.mime)], [(1, 'image/jpeg'), (2, 'image/gif')]);
      });

      test('$platform: nothing copied, or the paste was not allowed', () async {
        debugDefaultTargetPlatformOverride = platform;
        messenger.setMockMethodCallHandler(channel, (call) async => null);
        expect(await ClipboardMedia.readImage(), isNull);
      });
    }
  });
}
