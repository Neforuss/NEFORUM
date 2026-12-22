import 'package:flutter_test/flutter_test.dart';
import 'package:neforum_app/ui/queue/calendar_dates.dart';
import 'package:neforum_core/neforum_core.dart';

void main() {
  final base = DateTime(2026, 3, 8, 10);
  final later = DateTime(2026, 3, 9, 0, 15);
  final post = Post(
    id: 'a',
    text: 'Calendar',
    createdAt: base,
    updatedAt: later,
    scheduledAt: base.toUtc(),
    status: PostStatus.scheduled,
    targets: [
      const PostTarget(accountId: 'one'),
      PostTarget(
        accountId: 'two',
        overrides: PostOverrides(scheduledAt: later.toUtc()),
      ),
      PostTarget(
        accountId: 'three',
        overrides: PostOverrides(scheduledAt: DateTime(2026, 3, 8, 9)),
      ),
    ],
  );

  test('local days merge networks, keep the earliest time and exclude drafts', () {
    final days = calendarDays([post, post.copyWith(status: PostStatus.draft)]);
    expect(days, hasLength(2));
    final first = days[DateTime(2026, 3, 8)]!.single;
    expect(first.multipleDays, isTrue);
    expect(first.targets.map((t) => t.accountId), ['one', 'three']);
    expect(first.time.hour, 9);
    final second = days[DateTime(2026, 3, 9)]!.single;
    expect(second.post, same(post));
    expect(second.time, later);
  });

  test('published time takes precedence over later edits and scheduled time', () {
    final sent = DateTime(2026, 3, 7, 23, 59);
    final days = calendarDays([
      post.copyWith(
        status: PostStatus.partial,
        targets: [
          PostTarget(
            accountId: 'one',
            status: TargetStatus.published,
            result: PublishResult.ok(publishedAt: sent.toUtc()),
          ),
          const PostTarget(accountId: 'two', status: TargetStatus.failed),
        ],
      ),
    ]);
    expect(days.keys.single, DateTime(2026, 3, 7));
    expect(days.values.single.single.time, sent);
  });

  test('civil month rows follow local week starts through clock changes', () {
    for (final month in [3, 11]) {
      final start = DateTime(2026, month);
      final sunday = monthCells(start, 0);
      final monday = monthCells(start, 1);
      expect(sunday.first, start);
      expect(monday.indexOf(start), 6);
      expect(monday.length % 7, 0);
      expect(monday.nonNulls.map((date) => date.day), [for (var i = 1; i <= DateTime(2026, month + 1, 0).day; i++) i]);
    }
    expect(monthCells(DateTime(2028, 2), 1).nonNulls.last.day, 29);
  });
}
