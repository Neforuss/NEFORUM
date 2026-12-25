// Saved text: older settings load, insert at the cursor, hashtags without
// duplicates, add/rename/edit/delete, undo and the character counter.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neforum_app/platform/storage.dart';
import 'package:neforum_app/state/composer.dart';
import 'package:neforum_app/state/device_transfer.dart';
import 'package:neforum_app/state/providers.dart';
import 'package:neforum_app/state/saved_text.dart';
import 'package:neforum_app/state/services.dart';
import 'package:neforum_app/state/settings.dart';
import 'package:neforum_app/theme/app_theme.dart';
import 'package:neforum_app/theme/tokens.dart';
import 'package:neforum_app/ui/compose/editor_card.dart';
import 'package:neforum_app/ui/compose/rich_text.dart';
import 'package:neforum_app/ui/compose/saved_text.dart';
import 'package:neforum_core/neforum_core.dart' hide Visibility;

class _Harness {
  late ProviderContainer container;
  final FocusNode mainFocus = FocusNode();
}

Future<AppStorage> _tempStorage() async {
  final dir = Directory.systemTemp.createTempSync('nf-saved-');
  addTearDown(() {
    try {
      dir.deleteSync(recursive: true);
    } on Object {
      // Windows may still hold the folder.
    }
  });
  final storage = await openAppStorage(overrideDir: dir.path);
  await storage.writeJson('settings.json', {'onboarded': true, 'updateCheck': 'off'});
  return storage;
}

Future<_Harness> _pump(WidgetTester t, {Size size = const Size(1400, 1100)}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final storage = (await t.runAsync(_tempStorage))!;
  final s = (await t.runAsync(() => AppServices.create(demo: true, storage: storage)))!;
  final h = _Harness();
  addTearDown(h.mainFocus.dispose);
  final accounts = [
    ConnectedAccount(id: 'acct-mastodon', platformId: 'mastodon', tier: PlatformTier.openApi, displayName: 'mastodon', createdAt: DateTime.utc(2026, 10, 1)),
  ];
  await t.pumpWidget(ProviderScope(
    overrides: [
      servicesProvider.overrideWithValue(s),
      isDemoProvider.overrideWithValue(false),
      accountsProvider.overrideWith((ref) => Stream.value(accounts)),
    ],
    child: MaterialApp(
      theme: buildTheme(Brightness.light, AccentChoice.neforum),
      home: Scaffold(
        body: SingleChildScrollView(child: EditorCard(focusNode: h.mainFocus)),
      ),
    ),
  ));
  await t.pump(const Duration(milliseconds: 100));
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
  await t.pump(const Duration(milliseconds: 100));
  h.container = ProviderScope.containerOf(t.element(find.byType(MaterialApp)));
  h.container.read(composerProvider.notifier)
    ..reset(keepTargets: false)
    ..selectAccounts(['acct-mastodon']);
  await t.pump();
  return h;
}

/// Lets real storage writes finish, then draws a few frames. [pumpAndSettle]
/// is not used: the composer can keep a ticker going.
Future<void> _flush(WidgetTester t) async {
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _saveItems(WidgetTester t, _Harness h, List<SavedText> items) async {
  await t.runAsync(() => h.container.read(settingsProvider.notifier).update((s) => s.copyWith(savedText: items)));
  await t.pump();
}

/// Tests run as Android unless told otherwise, and there the panel is a sheet.
final _desktop = TargetPlatformVariant.only(TargetPlatform.windows);

void main() {
  test('an older settings file without savedText loads as empty', () {
    expect(AppSettings.fromJson(const {'themeMode': 'dark'}).savedText, isEmpty);
    expect(AppSettings.fromJson(const {'savedText': 'nope'}).savedText, isEmpty);
    expect(AppSettings.fromJson(const {
      'savedText': [
        {'id': 'a', 'name': 'Hi', 'text': 'Hello', 'kind': 'phrase'},
        {'id': 1},
      ]
    }).savedText, hasLength(1));
  });

  test('saved text travels with Sync; a reset to none travels too', () {
    const item = SavedText(id: 'a', name: 'Hi', text: 'Hello', kind: SavedTextKind.phrase);
    const s = AppSettings(savedText: [item]);
    expect(kExportableSettings, contains('savedText'));
    expect(syncedSettings(s)['savedText'], [item.toJson()]);
    expect(syncedSettings(const AppSettings())['savedText'], isEmpty);
    expect(withImportedSettings(const AppSettings(), {'savedText': [item.toJson()]}).savedText.single.text, 'Hello');
  });

  test('hashtag groups merge without duplicates, as the Hashtags tool does', () {
    expect(mergeHashtags(['Launch'], '#launch #News, news'), ['Launch', 'News']);
    expect(parseHashtagGroup('  #a  a, #b '), ['a', 'b']);
  });

  testWidgets('one tap inserts a phrase at the cursor, updates the counter, and undo restores', (tester) async {
    final h = await _pump(tester);
    await _saveItems(tester, h, const [
      SavedText(id: 'p1', name: 'Sign-off', text: ' Thanks!', kind: SavedTextKind.phrase),
    ]);
    final field = find.byWidgetPredicate((w) => w is TextField && w.controller is HighlightController);
    await tester.tap(field);
    await tester.enterText(field, 'Hello');
    // UndoHistory throttles stack pushes by 500 ms.
    await tester.pump(const Duration(milliseconds: 600));
    final controller = tester.widget<TextField>(field).controller!;
    controller.selection = const TextSelection.collapsed(offset: 5);
    expect(find.byKey(const Key('saved-text-button')), findsOneWidget);
    await tester.tap(find.byTooltip('Saved text'));
    await _flush(tester);
    expect(find.byKey(const Key('saved-text-panel')), findsOneWidget);
    await tester.tap(find.text('Sign-off'));
    await _flush(tester);
    expect(h.container.read(composerProvider).text, 'Hello Thanks!');
    expect(find.textContaining('left'), findsWidgets);
    await tester.pump(const Duration(milliseconds: 600));
    h.mainFocus.requestFocus();
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(controller.text, 'Hello');
    expect(h.container.read(composerProvider).text, 'Hello');
  }, variant: _desktop);

  testWidgets('a hashtag group goes into the post tags without duplicates', (tester) async {
    final h = await _pump(tester);
    h.container.read(composerProvider.notifier).setTags(['launch']);
    await _saveItems(tester, h, const [
      SavedText(id: 'h1', name: 'News', text: '#Launch #news', kind: SavedTextKind.hashtags),
    ]);
    await tester.tap(find.byTooltip('Saved text'));
    await _flush(tester);
    await tester.tap(find.text('News'));
    await _flush(tester);
    expect(h.container.read(composerProvider).tags, ['launch', 'news']);
  });

  testWidgets('add, rename, edit, delete and undo the delete', (tester) async {
    final h = await _pump(tester);
    List<SavedText> saved() => h.container.read(settingsProvider).savedText;
    Finder box(String hint) => find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == hint);
    Future<void> tap(Finder f) async {
      await tester.tap(f);
      await _flush(tester);
    }

    Future<void> menu(String item) async {
      await tap(find.byKey(ValueKey('saved-menu-${saved().single.id}')));
      await tap(find.text(item));
    }

    await tap(find.byTooltip('Saved text'));
    await tap(find.text('Add'));
    await tester.enterText(box('Name'), 'Bio');
    await tester.pump();
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Save')).onPressed, isNull, reason: 'no text yet');
    await tester.enterText(box('Text'), 'link in bio');
    await tester.pump();
    // A stray click outside keeps what is being written.
    await tester.tapAt(const Offset(1390, 1090));
    await _flush(tester);
    expect(box('Name'), findsOneWidget);
    await tap(find.text('Save'));
    expect(saved().single.name, 'Bio');
    expect(find.byType(ListTile), findsOneWidget);

    await menu('Edit');
    await tester.enterText(box('Name'), 'Site');
    await tester.enterText(box('Text'), 'example.com');
    await tester.pump();
    await tap(find.text('Save'));
    expect((saved().single.name, saved().single.text), ('Site', 'example.com'));

    final before = saved().single;
    await menu('Delete');
    expect(saved(), isEmpty);
    await tap(find.text('Undo delete'));
    expect(saved().single.toJson(), before.toJson());
    expect(find.text('Undo delete'), findsNothing);
    // What is on disk is what a restart, and Sync, read.
    // Each change is a write of its own, one after the other.
    Object? onDisk;
    for (var i = 0; i < 25 && '$onDisk' != '${[before.toJson()]}'; i++) {
      await _flush(tester);
      onDisk = (await tester.runAsync(() => h.container.read(servicesProvider).storage.readJson('settings.json')))!['savedText'];
    }
    expect(onDisk, [before.toJson()]);
  }, variant: _desktop);

  testWidgets('a click outside and Escape close the panel', (tester) async {
    await _pump(tester);
    Future<void> open() async {
      await tester.tap(find.byTooltip('Saved text'));
      await _flush(tester);
      expect(find.byKey(const Key('saved-text-panel')), findsOneWidget);
    }

    await open();
    await tester.tapAt(const Offset(1390, 1090));
    await _flush(tester);
    expect(find.byKey(const Key('saved-text-panel')), findsNothing);
    await open();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await _flush(tester);
    expect(find.byKey(const Key('saved-text-panel')), findsNothing);
  }, variant: _desktop);

  testWidgets('the Hashtags tool offers the saved groups, without duplicates', (tester) async {
    final h = await _pump(tester);
    h.container.read(composerProvider.notifier).setTags(['launch']);
    await _saveItems(tester, h, const [
      SavedText(id: 'h1', name: 'News group', text: '#Launch #news', kind: SavedTextKind.hashtags),
      SavedText(id: 'p1', name: 'A phrase', text: 'Hi', kind: SavedTextKind.phrase),
    ]);
    await tester.tap(find.byTooltip('Hashtags'));
    await _flush(tester);
    expect(find.text('A phrase'), findsNothing);
    await tester.tap(find.text('News group'));
    await _flush(tester);
    await tester.tap(find.text('Save'));
    await _flush(tester);
    expect(h.container.read(composerProvider).tags, ['launch', 'news']);
  });

  testWidgets('on a phone a sheet opens, one tap inserts and closes it, and the editor clears the keyboard', (tester) async {
    final h = await _pump(tester, size: const Size(360, 740));
    await _saveItems(tester, h, const [SavedText(id: 'p1', name: 'Site', text: 'example.com', kind: SavedTextKind.link)]);
    Future<void> open() async {
      await tester.tap(find.byTooltip('Saved text'));
      await _flush(tester);
    }

    await open();
    expect(find.byKey(const Key('saved-text-panel')), findsNothing);
    await tester.tap(find.text('Site'));
    await _flush(tester);
    expect(find.byType(SavedTextPanel), findsNothing);
    expect(h.container.read(composerProvider).text, 'example.com');

    await open();
    await tester.tap(find.text('Add'));
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await _flush(tester);
    expect(tester.getRect(find.text('Save')).bottom, lessThanOrEqualTo(740 - 320));
    expect(tester.takeException(), isNull);
  });
}
