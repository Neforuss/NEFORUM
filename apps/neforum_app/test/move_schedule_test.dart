// Moving scheduled posts: never twice, never lost, never at a time that sends
// them at once. And the time slots that suggest when to post.

import 'package:flutter_test/flutter_test.dart';
import 'package:neforum_app/state/composer.dart';
import 'package:neforum_app/state/posting_slots.dart';
import 'package:neforum_app/state/scheduler.dart';
import 'package:neforum_app/state/settings.dart';
import 'package:neforum_core/neforum_core.dart';

class _Failing extends InMemoryPostRepository {
  bool fail = false;
  @override
  Future<void> upsert(Post post) async {
    if (fail) throw StateError('disk full');
    await super.upsert(post);
  }
}

void main() {
  final now = DateTime(2030, 3, 1);
  final from = DateTime(2030, 3, 8, 9);
  final to = DateTime(2030, 3, 9, 9);
  final post = Post(id: 'p', text: 'hi', createdAt: now, updatedAt: now, status: PostStatus.scheduled, scheduledAt: from, targets: [
    PostTarget(accountId: 'done', status: TargetStatus.published, overrides: PostOverrides(scheduledAt: DateTime(2030, 3, 7, 9))),
    PostTarget(accountId: 'first', overrides: PostOverrides(scheduledAt: from)),
    PostTarget(accountId: 'later', overrides: PostOverrides(scheduledAt: DateTime(2030, 3, 9, 15))),
  ]);
  final held = post.copyWith(targets: [const PostTarget(accountId: 'held', status: TargetStatus.heldByPlatform)]);

  late _Failing repo;
  setUp(() async {
    repo = _Failing();
    await repo.upsert(post);
  });
  Future<Post> move({DateTime? at, DateTime? clock, bool busy = false, Post? source, Future<void> Function()? release}) =>
      moveSchedule(repo, source ?? post, at ?? to, now: () => clock ?? now, busy: () => busy, release: release);

  test('every network keeps its time of day, over a clock change too; a published one is not touched', () {
    // 10 March 2030 is a clock change in the US: 24 hours later is not 15:00 there.
    final moved = rescheduledPost(post, to, now);
    expect(moved.scheduledAt, to);
    expect(moved.targetFor('done')!.status, TargetStatus.published);
    expect(moved.targetFor('done')!.overrides.scheduledAt, DateTime(2030, 3, 7, 9));
    expect(moved.targetFor('later')!.overrides.scheduledAt, DateTime(2030, 3, 10, 15));
    expect(onOtherDay(DateTime(2030, 3, 9, 15), DateTime(2030, 3, 9), DateTime(2030, 3, 31)), DateTime(2030, 3, 31, 15));
  });

  group('refused, and the post stays as it was', () {
    Future<void> refused(Future<Post> Function() run) async {
      final before = await repo.get('p');
      await expectLater(run(), throwsA(isA<MoveRefused>()));
      expect(await repo.get('p'), same(before));
    }

    test('while it goes out', () => refused(() => move(clock: from.add(const Duration(seconds: 20)))));
    test('while a run or the composer has it', () => refused(() => move(busy: true)));
    test('to a time that has passed', () => refused(() => move(at: now.subtract(const Duration(hours: 1)))));
    test('when a network holds it and nothing can take it back', () async {
      await repo.upsert(held);
      await refused(() => move(source: held));
    });
    test('when it went out since the list was drawn', () async {
      await repo.upsert(post.copyWith(status: PostStatus.publishing));
      await refused(move);
    });
    test('when it was deleted', () async {
      await repo.delete('p');
      await refused(move);
    });
    test('when another network would then go at once', () async {
      // The later network's day is first in the list: the post moves back so
      // far that its other time falls before now.
      final apart = post.copyWith(scheduledAt: DateTime(2030, 3, 9, 15), targets: [
        PostTarget(accountId: 'a', overrides: PostOverrides(scheduledAt: DateTime(2030, 3, 5, 9))),
        PostTarget(accountId: 'b', overrides: PostOverrides(scheduledAt: DateTime(2030, 3, 9, 15))),
      ]);
      await repo.upsert(apart);
      await refused(() => move(source: apart, at: DateTime(2030, 3, 2, 15)));
    });
  });

  test('a post this device missed can be moved', () async {
    expect((await move(at: DateTime(2030, 3, 20, 9), clock: from.add(const Duration(hours: 3)))).scheduledAt, DateTime(2030, 3, 20, 9));
  });

  test('the same drop twice moves it once, and it goes out once, at the new time', () async {
    final first = await move();
    await expectLater(move(), throwsA(isA<MoveRefused>()));
    expect(await repo.get('p'), same(first));
    expect(await repo.due(from), isEmpty);
    expect(await stillDue(repo, post, from), isFalse, reason: 'a run that read the old time before the move');
    expect(await repo.due(to), hasLength(1));
  });

  test('the same moment written in UTC is the same time, not a change', () async {
    expect((await move(source: post.copyWith(scheduledAt: from.toUtc()))).scheduledAt, to);
  });

  test('a save that fails leaves the old time', () async {
    repo.fail = true;
    await expectLater(move(), throwsStateError);
    expect((await repo.due(from)).single, same(post));
  });

  test('a copy a network will not give back stops the move', () async {
    await repo.upsert(held);
    await expectLater(
      move(source: held, release: () async => throw const HeldCopiesException(platforms: ['Network'], reason: 'offline')),
      throwsA(isA<HeldCopiesException>()),
    );
    expect(await repo.get('p'), same(held));
  });

  group('networks on different days, one of them holding the post itself', () {
    // The holder's day is first; the post's own time is that of the next
    // network this device posts to.
    final early = DateTime(2030, 3, 8, 9), late = DateTime(2030, 3, 10, 15);
    final split = post.copyWith(scheduledAt: late, targets: [
      PostTarget(accountId: 'holder', status: TargetStatus.heldByPlatform, overrides: PostOverrides(scheduledAt: early)),
      PostTarget(accountId: 'device', overrides: PostOverrides(scheduledAt: late)),
    ]);
    // What taking a copy back does: the holder waits for this device again, and
    // the post's time becomes the earlier one.
    var releases = 0;
    Future<void> release() async {
      releases++;
      final p = (await repo.get('p'))!;
      await repo.upsert(p.copyWith(targets: [for (final t in p.targets) t.isHeldByPlatform ? t.copyWith(status: TargetStatus.pending) : t]).withScheduleFromTargets());
    }

    setUp(() => releases = 0);

    test('both days move by the same amount', () async {
      await repo.upsert(split);
      final moved = await move(source: split, at: DateTime(2030, 3, 12, 15), release: release);
      expect(moved.targetFor('holder')!.overrides.scheduledAt, DateTime(2030, 3, 10, 9));
      expect(moved.targetFor('device')!.overrides.scheduledAt, DateTime(2030, 3, 12, 15));
      expect(moved.scheduledAt, DateTime(2030, 3, 10, 9));
    });

    test('Undo works after the network took its copy, which changes the time of the post', () async {
      final both = split.copyWith(scheduledAt: early, targets: [for (final t in split.targets) t.copyWith(status: TargetStatus.pending)]);
      await repo.upsert(both);
      final moved = await move(source: both, at: DateTime(2030, 3, 11, 9));
      await repo.upsert(moved.withTarget(moved.targetFor('holder')!.copyWith(status: TargetStatus.heldByPlatform)).withScheduleFromTargets());
      final back = await move(source: moved, at: early, release: release);
      expect(back.scheduledAt, early);
      expect(back.targetFor('holder')!.overrides.scheduledAt, early);
      expect(back.targetFor('device')!.overrides.scheduledAt, late);
    });

    test('a move that would be refused takes no copy back', () async {
      await repo.upsert(split);
      await expectLater(move(source: split, at: DateTime(2030, 3, 2, 15), release: release), throwsA(isA<MoveRefused>()));
      expect(releases, 0);
      expect(await repo.get('p'), same(split));
    });

    test('a background run that starts while copies are taken back stops the move', () async {
      await repo.upsert(split);
      var running = false;
      await expectLater(
        moveSchedule(repo, split, DateTime(2030, 3, 12, 15), now: () => now, busy: () => running, refresh: () async => running = releases > 0, release: release),
        throwsA(isA<MoveRefused>()),
      );
      expect((await repo.get('p'))!.targetFor('device')!.overrides.scheduledAt, late);
    });
  });

  test('a network waiting to try again waits for the new time instead', () async {
    final tried = DateTime(2030, 3, 8, 9, 1);
    final retry = post.copyWith(targets: [
      PostTarget(accountId: 'again', attempts: 1, lastAttemptAt: tried, overrides: PostOverrides(scheduledAt: from)),
      PostTarget(accountId: 'later', overrides: PostOverrides(scheduledAt: DateTime(2030, 3, 9, 15))),
    ]).withScheduleFromTargets();
    await repo.upsert(retry);
    final clock = tried.add(const Duration(minutes: 5));
    final moved = await move(source: retry, at: DateTime(2030, 3, 10, 9, 1), clock: clock);
    expect(moved.scheduledAt, DateTime(2030, 3, 10, 9, 1));
    expect(moved.isTargetDue(moved.targetFor('again')!, clock), isFalse);
    expect(moved.targetFor('later')!.overrides.scheduledAt, DateTime(2030, 3, 11, 15));
    expect(await repo.due(clock), isEmpty);
  });

  test('a post every network already has is not scheduled again', () async {
    final all = post.copyWith(targets: const [PostTarget(accountId: 'a', status: TargetStatus.published)]);
    await repo.upsert(all);
    await expectLater(move(source: all), throwsA(isA<MoveRefused>()));
  });

  test('a network that went out since the list was drawn stops the move', () async {
    await repo.upsert(post.withTarget(post.targetFor('first')!.copyWith(status: TargetStatus.published)).withScheduleFromTargets());
    await expectLater(move(), throwsA(isA<MoveRefused>()));
  });

  test('a draft with a time per network keeps the distance between them', () async {
    final draft = post.copyWith(status: PostStatus.draft, clearScheduledAt: true);
    await repo.upsert(draft);
    final moved = await move(source: draft, at: DateTime(2030, 3, 20, 9));
    expect(moved.scheduledAt, DateTime(2030, 3, 20, 9));
    expect(moved.targetFor('later')!.overrides.scheduledAt, DateTime(2030, 3, 21, 15));
  });

  group('time slots', () {
    // 1 March 2030 is a Friday.
    final slots = parsePostingSlots(['09:00 135', '18:30 5', 'later', '25:00 1', '09:00 8']);

    test('read and written; what cannot be read is skipped', () => expect([for (final s in slots) '$s'], ['09:00 135', '18:30 5']));

    test('settings saved by 1.4.4 have none; damaged ones are left out; the rest survive a save', () {
      final old = const AppSettings().toJson()..remove('postingSlots');
      expect(AppSettings.fromJson(old).postingSlots, isEmpty);
      expect(AppSettings.fromJson({...old, 'postingSlots': ['09:00 1', 7, null]}).postingSlots, ['09:00 1']);
      expect(AppSettings.fromJson(const AppSettings(postingSlots: ['09:00 1']).toJson()).postingSlots, ['09:00 1']);
    });

    test('the next free one skips the past, other days and what is taken', () {
      expect(nextFreeSlot(slots, {}, now), DateTime(2030, 3, 1, 9));
      expect(nextFreeSlot(slots, {}, DateTime(2030, 3, 1, 9)), DateTime(2030, 3, 1, 18, 30));
      expect(nextFreeSlot(slots, {}, DateTime(2030, 3, 1, 19)), DateTime(2030, 3, 4, 9));
      final plain = post.copyWith(scheduledAt: DateTime(2030, 3, 1, 9), targets: const [PostTarget(accountId: 'a')]);
      final taken = takenMinutes([plain, plain.copyWith(status: PostStatus.draft, scheduledAt: DateTime(2030, 3, 1, 18, 30))]);
      expect(nextFreeSlot(slots, taken, now), DateTime(2030, 3, 1, 18, 30));
      expect(nextFreeSlot(slots, takenMinutes([plain], exceptId: 'p'), now), DateTime(2030, 3, 1, 9), reason: 'the post being moved');
      expect(nextFreeSlot(const [], {}, now), isNull);
    });

    test('a network with its own time takes that slot', () {
      expect(freeSlotsOn(DateTime(2030, 3, 8), slots, takenMinutes([post]), now), [DateTime(2030, 3, 8, 18, 30)]);
    });

    test('a time the clocks skip that day is not offered', () {
      // 2:30 does not exist: the zone answers 3:30.
      final zone = LocalZone(momentOf: (y, mo, d, h, mi) => d == 1 && h == 2 ? DateTime(y, mo, d, 3, mi) : DateTime(y, mo, d, h, mi));
      expect(nextFreeSlot(parsePostingSlots(['02:30 56']), {}, now, zone: zone), DateTime(2030, 3, 2, 2, 30));
    });
  });
}
