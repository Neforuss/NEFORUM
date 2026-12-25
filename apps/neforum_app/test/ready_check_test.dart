// Ready to post: only real problems, each with a way to fix it, and never a
// second publish. A clean post gets no extra step.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neforum_app/platform/storage.dart';
import 'package:neforum_app/state/composer.dart';
import 'package:neforum_app/state/providers.dart';
import 'package:neforum_app/state/ready_check.dart';
import 'package:neforum_app/state/services.dart';
import 'package:neforum_app/state/settings.dart';
import 'package:neforum_app/state/sign_in_risks.dart';
import 'package:neforum_app/ui/compose/action_bar.dart';
import 'package:neforum_app/ui/compose/customize_sheet.dart';
import 'package:neforum_app/ui/compose/media_tray.dart';
import 'package:neforum_app/ui/compose/ready_check_sheet.dart';
import 'package:neforum_app/ui/root.dart';
import 'package:neforum_app/widgets/buttons.dart';
import 'package:neforum_core/neforum_core.dart' hide Visibility;

class _MemoryStorage implements AppStorage {
  final Map<String, Object> _json = {};
  final Map<String, Uint8List> _media = {};
  @override
  String? get dataDir => null;
  @override
  Future<Map<String, dynamic>?> readJson(String name) async => _json[name] as Map<String, dynamic>?;
  @override
  Future<void> writeJson(String name, Object data) async => _json[name] = data;
  @override
  Future<String> saveMedia(String id, String extension, Uint8List bytes) async {
    final path = 'mem://$id.$extension';
    _media[path] = bytes;
    return path;
  }

  @override
  Future<Uint8List> readMedia(String path) async => _media[path] ?? (throw StateError('missing $path'));
  @override
  Future<void> deleteMedia(String path) async => _media.remove(path);
  @override
  Future<int> mediaBytes() async => 0;
  @override
  Widget image(String path, {BoxFit fit = BoxFit.cover, double? width, double? height, int? cacheWidth}) =>
      SizedBox(width: width, height: height, child: const ColoredBox(color: Color(0xFF777777)));
}

ConnectedAccount _acct(String id, String platform, {PlatformTier tier = PlatformTier.openApi, String? handle}) => ConnectedAccount(
      id: id,
      platformId: platform,
      tier: tier,
      displayName: platform,
      handle: handle,
      createdAt: DateTime.utc(2026, 1, 1),
    );

TargetPreview _preview(ConnectedAccount a, {List<ValidationIssue> issues = const []}) => TargetPreview(
      target: PostTarget(accountId: a.id),
      account: a,
      descriptor: builtinRegistry().descriptor(a.platformId)!,
      variant: const PostVariant(text: 'Hello'),
      issues: issues,
    );

MediaAttachment _photo(String id, String path) =>
    MediaAttachment(id: id, path: path, mimeType: 'image/jpeg', sizeBytes: 1000, width: 800, height: 800, fileName: '$id.jpg', altText: 'A photo');

SignInRisk _risk(String id, SignInRiskKind kind, {bool probable = false}) =>
    SignInRisk(accountId: id, platformId: 'bluesky', network: 'Bluesky', kind: kind, text: 'long words', probable: probable);

const _leftOut = ValidationIssue.warning('media.left_out', 'A hand-off to Instagram is one post: 2 more file(s) left out', field: 'media');
const _noSubreddit = ValidationIssue.error('reddit.subreddit_required', 'Choose a subreddit for this post', field: 'subreddit');

void main() {
  group('what is listed', () {
    final bluesky = _acct('b', 'bluesky');
    final reddit = _acct('r', 'reddit', tier: PlatformTier.byokApi);
    final instagram = _acct('i', 'instagram', tier: PlatformTier.handoff);

    test('nothing for a clean post', () {
      expect(collectReadyCheck(previews: [_preview(bluesky)], risks: const []).isClean, isTrue);
    });

    test('nothing for notes and ordinary warnings', () {
      final check = collectReadyCheck(previews: [
        _preview(bluesky, issues: const [
          ValidationIssue.info('text.threaded', 'Published as a 2-part thread on Bluesky', field: 'text'),
          ValidationIssue.warning('hashtags.too_many', '4 hashtags; Bluesky allows 2', field: 'text'),
        ]),
      ], risks: const []);
      expect(check.isClean, isTrue);
    });

    test('a missing destination and the files a hand-off leaves out, not the fine network', () {
      final check = collectReadyCheck(previews: [
        _preview(bluesky),
        _preview(reddit, issues: const [_noSubreddit]),
        _preview(instagram, issues: const [_leftOut]),
      ], risks: const []);
      expect([for (final p in check.problems) (p.accountId, p.warning, p.fix)],
          [('r', false, ReadyFix.customize), ('i', true, ReadyFix.customize)]);
      expect(check.onlyWarnings, isFalse);
      expect(check.blockedIds, {'r'});
      expect(check.canPostTheRest, isTrue);
    });

    test('warnings alone offer Post anyway, not Post the rest', () {
      final check = collectReadyCheck(previews: [_preview(instagram, issues: const [_leftOut])], risks: const []);
      expect(check.onlyWarnings, isTrue);
      expect(check.canPostTheRest, isFalse);
    });

    test('no Post the rest when the only other account is switched off', () {
      final off = _acct('off', 'bluesky').copyWith(enabled: false);
      final check = collectReadyCheck(previews: [_preview(reddit, issues: const [_noSubreddit]), _preview(off)], risks: const []);
      expect(check.accountIds, {'r'});
      expect(check.canPostTheRest, isFalse);
    });

    test('a missing file belongs to the whole post: no Post the rest', () {
      final check = collectReadyCheck(
          previews: [_preview(bluesky), _preview(reddit, issues: const [_noSubreddit])], risks: const [], missingFiles: [_photo('shot', 'gone')]);
      expect(check.problems.first.accountLabel, 'shot.jpg');
      expect(check.problems.first.mediaId, 'shot');
      expect(check.canPostTheRest, isFalse);
      expect(check.onlyWarnings, isFalse);
    });

    test('an ended sign-in blocks posting now; an estimate, or time to reconnect, only warns', () {
      ReadyCheck of(SignInRisk r, {bool scheduling = false}) => collectReadyCheck(previews: [_preview(bluesky)], risks: [r], scheduling: scheduling);
      for (final kind in [SignInRiskKind.ended, SignInRiskKind.refused]) {
        expect(of(_risk('b', kind)).blockedIds, {'b'}, reason: '$kind');
        expect(of(_risk('b', kind), scheduling: true).onlyWarnings, isTrue, reason: '$kind');
      }
      expect(of(_risk('b', SignInRiskKind.ended, probable: true)).onlyWarnings, isTrue);
      expect(of(_risk('b', SignInRiskKind.ended)).problems.single.fix, ReadyFix.signIn);
    });

    test('scheduling asks about every way the post can miss a network', () {
      for (final kind in SignInRiskKind.values) {
        final check = collectReadyCheck(previews: [_preview(bluesky)], risks: [_risk('b', kind)], scheduling: true);
        expect(check.isClean, !_risk('b', kind).mayMiss, reason: '$kind');
      }
    });

    test('two accounts on one network are told apart', () {
      final check = collectReadyCheck(previews: [
        _preview(_acct('1', 'reddit', handle: 'u/one'), issues: const [_noSubreddit]),
        _preview(_acct('2', 'reddit', handle: 'u/two'), issues: const [_noSubreddit]),
      ], risks: const []);
      expect([for (final p in check.problems) p.accountLabel], ['Reddit, u/one', 'Reddit, u/two']);
    });

    test('Fix goes where the problem can be solved', () {
      ReadyFix fix(String code, [String? field]) => readyFixFor(ValidationIssue.error(code, '', field: field));
      expect(fix('media.required', 'media'), ReadyFix.media);
      expect(fix('media.too_many', 'media'), ReadyFix.customize);
      expect(fix('media.host_missing', 'media'), ReadyFix.settings);
      expect(fix('account.not_connected', 'account'), ReadyFix.signIn);
      expect(fix('pinterest.no_board', 'account'), ReadyFix.signIn);
      expect(fix('lemmy.community_required', 'account'), ReadyFix.customize);
      expect(fix('poll.option_count', 'poll'), ReadyFix.compose);
      expect(fix('text.too_long', 'text'), ReadyFix.customize);
    });
  });

  test('a file on disk is readable only while it is there and not empty', () async {
    final dir = Directory.systemTemp.createTempSync('nf-ready-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final storage = await openAppStorage(overrideDir: dir.path);
    final good = await storage.saveMedia('good', 'jpg', Uint8List.fromList([1, 2]));
    final empty = await storage.saveMedia('empty', 'jpg', Uint8List(0));
    expect(await canReadMedia(storage, good), isTrue);
    expect(await canReadMedia(storage, empty), isFalse);
    expect(await canReadMedia(storage, '${dir.path}/gone.jpg'), isFalse);
  });

  group('in the composer', () {
    late AppServices services;
    var picks = <MediaAttachment>[];

    Future<ProviderContainer> boot(WidgetTester tester, {Size size = const Size(1600, 1000)}) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      services = (await tester.runAsync(() => AppServices.create(demo: true, storage: _MemoryStorage())))!;
      await tester.pumpWidget(ProviderScope(overrides: [
        servicesProvider.overrideWithValue(services),
        mediaPickerProvider.overrideWithValue((context) async => (added: picks, rejected: <String>[])),
      ], child: const NeforumApp()));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
      final c = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
      // Finished posts stay, so the tests can count them.
      await tester.runAsync(
          () => c.read(settingsProvider.notifier).update((s) => s.copyWith(publishedPostRetention: PublishedPostRetention.retainIndefinitely)));
      return c;
    }

    String idOf(ProviderContainer c, String platform) =>
        c.read(accountListProvider).firstWhere((a) => a.platformId == platform && a.tier.isAutomatic).id;

    Future<void> write(WidgetTester tester, ProviderContainer c, List<String> platforms) async {
      c.read(composerProvider.notifier)
        ..reset(keepTargets: false)
        ..selectAccounts([for (final p in platforms) idOf(c, p)])
        ..setText('Hello from the ready check');
      await tester.pump();
    }

    final post = find.descendant(of: find.byType(ComposerActionBar), matching: find.byType(PrimaryAction));
    final sheet = find.byType(ReadyCheckSheet);

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    /// Lets the demo networks answer: they take a moment each.
    Future<void> finishRun(WidgetTester tester) async {
      for (var i = 0; i < 40; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
        await tester.pump(const Duration(milliseconds: 250));
      }
    }

    Future<List<Post>> written(WidgetTester tester) async =>
        [for (final p in (await tester.runAsync(() => services.posts.all()))!) if (p.text == 'Hello from the ready check') p];

    testWidgets('a clean post goes out with no extra step, once for a double tap', (tester) async {
      final c = await boot(tester);
      await write(tester, c, ['bluesky']);
      final press = tester.widget<PrimaryAction>(post).onPressed!;
      await tester.tap(post);
      press();
      await settle(tester);
      expect(sheet, findsNothing);
      await finishRun(tester);
      expect(await written(tester), hasLength(1));
    });

    testWidgets('Post with a blocked network lists only that one; Go back sends nothing', (tester) async {
      final c = await boot(tester);
      await write(tester, c, ['bluesky', 'reddit']);
      await tester.tap(post);
      await settle(tester);
      expect(find.text('Check before posting'), findsOneWidget);
      expect(find.descendant(of: sheet, matching: find.text('Reddit')), findsOneWidget);
      expect(find.descendant(of: sheet, matching: find.textContaining('Bluesky')), findsNothing);
      expect(find.text('Fix'), findsOneWidget);
      expect(find.text('Post anyway'), findsNothing, reason: 'an error cannot go out');
      await tester.tap(find.text('Go back'));
      await settle(tester);
      expect(sheet, findsNothing);
      expect(await written(tester), isEmpty);
      expect(c.read(composerProvider).text, 'Hello from the ready check');
    });

    testWidgets('a double tap, and Post again while the check is open, open one check and publish once', (tester) async {
      final c = await boot(tester);
      await write(tester, c, ['bluesky', 'reddit']);
      final press = tester.widget<PrimaryAction>(post).onPressed!;
      await tester.tap(post);
      press();
      await settle(tester);
      expect(sheet, findsOneWidget);
      // The barrier takes a tap; the shortcut runs this same callback.
      press();
      await settle(tester);
      expect(sheet, findsOneWidget);
      await tester.tap(find.text('Post the rest'));
      await tester.pump();
      press();
      await finishRun(tester);
      final posts = await written(tester);
      expect(posts, hasLength(1));
      expect([for (final t in posts.single.targets) t.accountId], [idOf(c, 'bluesky')]);
      expect(posts.single.targets.single.status, TargetStatus.published);
      expect(c.read(composerProvider).selected, {idOf(c, 'bluesky'), idOf(c, 'reddit')}, reason: 'the next post starts with the same accounts');    });

    testWidgets('Fix opens the network\'s options, and Post works again after', (tester) async {
      final c = await boot(tester);
      await write(tester, c, ['bluesky', 'reddit']);
      await tester.tap(post);
      await settle(tester);
      await tester.tap(find.text('Fix'));
      await settle(tester);
      expect(sheet, findsNothing);
      expect(tester.widget<CustomizeSheet>(find.byType(CustomizeSheet)).preview.account.id, idOf(c, 'reddit'));
      await tester.tap(find.text('Cancel'));
      await settle(tester);
      await tester.tap(post);
      await settle(tester);
      expect(sheet, findsOneWidget);
    });

    testWidgets('Schedule the rest leaves the blocked network out', (tester) async {
      final c = await boot(tester);
      await write(tester, c, ['bluesky', 'reddit']);
      c.read(composerProvider.notifier).setSchedule(DateTime.now().add(const Duration(days: 1)));
      await tester.pump();
      await tester.tap(post);
      await settle(tester);
      expect(find.text('Check before scheduling'), findsOneWidget);
      await tester.tap(find.text('Schedule the rest'));
      await settle(tester);
      final posts = await written(tester);
      expect(posts.single.status, PostStatus.scheduled);
      expect([for (final t in posts.single.targets) t.accountId], [idOf(c, 'bluesky')]);
      await finishRun(tester);
    });

    testWidgets('a missing photo stops the post, and Fix puts another in its place', (tester) async {
      final c = await boot(tester);
      await write(tester, c, ['bluesky']);
      final kept = await tester.runAsync(() => services.storage.saveMedia('kept', 'jpg', Uint8List.fromList([1])));
      final fresh = await tester.runAsync(() => services.storage.saveMedia('fresh', 'jpg', Uint8List.fromList([1])));
      c.read(composerProvider.notifier).addMedia([_photo('gone', 'mem://gone.jpg'), _photo('kept', kept!)]);
      await tester.pump();
      await tester.tap(post);
      await settle(tester);
      expect(find.descendant(of: sheet, matching: find.text('gone.jpg')), findsOneWidget);
      expect(find.descendant(of: sheet, matching: find.text('kept.jpg')), findsNothing);
      expect(find.text('Post the rest'), findsNothing);
      expect(find.text('Post anyway'), findsNothing);

      // The picker closed with nothing chosen changes nothing.
      picks = [];
      await tester.tap(find.text('Fix'));
      await settle(tester);
      expect([for (final m in c.read(composerProvider).media) m.id], ['gone', 'kept']);

      picks = [_photo('fresh', fresh!)];
      await tester.tap(post);
      await settle(tester);
      await tester.tap(find.text('Fix'));
      await settle(tester);
      expect([for (final m in c.read(composerProvider).media) m.id], ['fresh', 'kept']);
    });

    testWidgets('fits a small phone, as a sheet', (tester) async {
      final c = await boot(tester, size: const Size(360, 640));
      await write(tester, c, ['bluesky', 'reddit']);
      await tester.tap(post);
      await settle(tester);
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(tester.getRect(find.text('Post the rest')).bottom, lessThanOrEqualTo(640));
      expect(tester.takeException(), isNull);
    });
  });
}
