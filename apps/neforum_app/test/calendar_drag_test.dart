// Dragging a post to another day in the month, for real, in the demo.

import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neforum_app/platform/storage.dart';
import 'package:neforum_app/state/providers.dart';
import 'package:neforum_app/state/services.dart';
import 'package:neforum_app/ui/activity/time_format.dart';
import 'package:neforum_app/ui/queue/calendar_dates.dart';
import 'package:neforum_app/ui/queue/calendar_month.dart';
import 'package:neforum_app/ui/root.dart';
import 'package:neforum_app/ui/router.dart';
import 'package:neforum_core/neforum_core.dart' hide Visibility;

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
  // The test font's letters are twice as wide as real ones, which overflows cards.
  setUpAll(() async {
    for (final (family, file) in [('Inter', 'Inter-Regular'), ('Inter', 'Inter-Medium'), ('Inter', 'Inter-SemiBold'), ('Bricolage', 'BricolageGrotesque-Bold')]) {
      await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(File('assets/fonts/$file.ttf').readAsBytesSync())))).load();
    }
  });

  testWidgets('a scheduled post is dragged to another day, keeps its time, and Undo puts it back; a past day refuses it', (tester) async {
    tester.view.physicalSize = const Size(1440, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final services = (await tester.runAsync(() => AppServices.create(demo: true, storage: _MemoryStorage())))!;
    // Alone in next month, so its cell is on screen whatever today is.
    final now = DateTime.now();
    final from = DateTime(now.year, now.month + 1, 10, 14, 5);
    final account = (await tester.runAsync(() => services.accounts.all()))!.firstWhere((a) => a.platformId == 'bluesky');
    await tester.runAsync(() => services.posts.upsert(Post(
        id: 'drag', text: 'Drag me', createdAt: now, updatedAt: now, status: PostStatus.scheduled, scheduledAt: from, targets: [PostTarget(accountId: account.id)])));
    await tester.pumpWidget(ProviderScope(overrides: [servicesProvider.overrideWithValue(services)], child: const NeforumApp()));
    await tester.pump(const Duration(milliseconds: 300));
    final c = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
    c.read(routerProvider).go('/queue');
    Future<void> settle() async {
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(const Duration(milliseconds: 150));
      }
    }

    await settle();
    await tester.tap(find.byTooltip('Next month'));
    await settle();

    final month = find.byType(CalendarMonth);
    Finder cell(int day) => find.ancestor(of: find.descendant(of: month, matching: find.text('$day')), matching: find.byType(DragTarget<CalendarEntry>)).first;
    Future<void> drag(int to) async {
      final start = tester.getCenter(find.descendant(of: month, matching: find.text('Drag me')));
      final g = await tester.startGesture(start, kind: PointerDeviceKind.mouse);
      await g.moveBy(const Offset(12, 12));
      await tester.pump();
      await g.moveTo(tester.getCenter(cell(to)));
      await tester.pump();
      await g.up();
      await settle();
    }

    await drag(18);
    expect(c.read(postByIdProvider('drag'))!.scheduledAt, DateTime(from.year, from.month, 18, 14, 5));
    await tester.tap(find.text('Undo'));
    await settle();
    expect(c.read(postByIdProvider('drag'))!.scheduledAt, from);

    // Past days take no post.
    await tester.tap(find.byTooltip('Previous month'));
    await settle();
    final target = tester.widgetList<DragTarget<CalendarEntry>>(find.byType(DragTarget<CalendarEntry>)).first;
    final entry = (post: c.read(postByIdProvider('drag'))!, time: from, targets: const <PostTarget>[], multipleDays: false);
    if (now.day > 1) {
      expect(target.onWillAcceptWithDetails!(DragTargetDetails(data: entry, offset: Offset.zero)), isFalse);
    }
    expect(dayOf(from).isAfter(dayOf(now)), isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('on a tablet a long press drags the later day of a post: both days move, what is out stays', (tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final services = (await tester.runAsync(() => AppServices.create(demo: true, storage: _MemoryStorage())))!;
    final now = DateTime.now();
    DateTime on(int day, int hour) => DateTime(now.year, now.month + 1, day, hour);
    // Accounts that hold nothing themselves, so the times stay on this device.
    final ids = [for (final p in ['bluesky', 'instagram', 'threads']) (await tester.runAsync(() => services.accounts.all()))!.firstWhere((a) => a.platformId == p).id];
    await tester.runAsync(() => services.posts.upsert(Post(id: 'drag', text: 'Drag me', createdAt: now, updatedAt: now, status: PostStatus.scheduled, scheduledAt: on(10, 9), targets: [
          PostTarget(accountId: ids[0], status: TargetStatus.published, lastAttemptAt: on(8, 9), overrides: PostOverrides(scheduledAt: on(8, 9))),
          PostTarget(accountId: ids[1], overrides: PostOverrides(scheduledAt: on(10, 9))),
          PostTarget(accountId: ids[2], overrides: PostOverrides(scheduledAt: on(12, 18))),
        ])));
    await tester.pumpWidget(ProviderScope(overrides: [servicesProvider.overrideWithValue(services)], child: const NeforumApp()));
    await tester.pump(const Duration(milliseconds: 300));
    final c = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
    c.read(routerProvider).go('/queue');
    Future<void> settle() async {
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(const Duration(milliseconds: 150));
      }
    }

    await settle();
    await tester.tap(find.byTooltip('Next month'));
    await settle();
    final month = find.byType(CalendarMonth);
    Finder cell(int day) => find.ancestor(of: find.descendant(of: month, matching: find.text('$day')), matching: find.byType(DragTarget<CalendarEntry>)).first;
    Future<void> drag(int from, int to, {required bool hold}) async {
      final g = await tester.startGesture(tester.getCenter(find.descendant(of: cell(from), matching: find.text('Drag me'))));
      await tester.pump(hold ? const Duration(milliseconds: 700) : const Duration(milliseconds: 20));
      await g.moveTo(tester.getCenter(cell(to)));
      await tester.pump();
      await g.up();
      await settle();
    }

    Post post() => c.read(postByIdProvider('drag'))!;
    // A quick swipe scrolls; what is already out cannot be picked up.
    await drag(12, 15, hold: false);
    await drag(8, 15, hold: true);
    expect(post().scheduledAt, on(10, 9));

    await drag(12, 15, hold: true);
    expect(post().targetFor(ids[0])!.overrides.scheduledAt, on(8, 9));
    expect(post().targetFor(ids[0])!.status, TargetStatus.published);
    expect(post().targetFor(ids[1])!.overrides.scheduledAt, on(13, 9));
    expect(post().targetFor(ids[2])!.overrides.scheduledAt, on(15, 18));
    expect(post().scheduledAt, on(13, 9));
    final format = TimeFormatting.from(c.read(settingsProvider), tester.element(month));
    expect(find.text('Moved to ${format.scheduled(on(15, 18))}'), findsOneWidget, reason: 'the day it was dropped on');

    await tester.tap(find.text('Undo'));
    await settle();
    expect([for (final id in ids) post().targetFor(id)!.overrides.scheduledAt], [on(8, 9), on(10, 9), on(12, 18)]);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 10));
  });
}
