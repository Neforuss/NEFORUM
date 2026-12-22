import 'package:neforum_core/neforum_core.dart';

import '../activity/time_format.dart';

typedef CalendarEntry = ({Post post, DateTime time, List<PostTarget> targets, bool multipleDays});

/// One entry per local date, even when several networks go out that day.
Map<DateTime, List<CalendarEntry>> calendarDays(Iterable<Post> posts) {
  final days = <DateTime, List<CalendarEntry>>{};
  for (final post in posts) {
    if (post.status == PostStatus.draft) continue;
    final times = <DateTime, DateTime>{};
    final targets = <DateTime, List<PostTarget>>{};
    void add(DateTime instant, [PostTarget? target]) {
      final time = instant.toLocal();
      final date = dayOf(time);
      if (!times.containsKey(date) || time.isBefore(times[date]!)) times[date] = time;
      if (target != null) (targets[date] ??= []).add(target);
    }

    for (final t in post.targets) {
      if (t.status == TargetStatus.published || t.status == TargetStatus.handedOff) {
        add(t.result?.publishedAt ?? t.lastAttemptAt ?? post.updatedAt, t);
      } else if (t.status == TargetStatus.heldByPlatform || (post.status == PostStatus.scheduled && !t.isDone)) {
        final at = t.result?.scheduledFor ?? post.dueAtFor(t);
        if (at != null) add(at, t);
      }
    }
    if (times.isEmpty) {
      if (post.status == PostStatus.published) add(post.updatedAt);
      if (post.status == PostStatus.scheduled && post.scheduledAt != null) add(post.scheduledAt!);
    }
    for (final date in times.keys) {
      (days[date] ??= []).add((post: post, time: times[date]!, targets: targets[date] ?? post.targets, multipleDays: times.length > 1));
    }
  }
  for (final entries in days.values) {
    entries.sort((a, b) => a.time.compareTo(b.time));
  }
  return days;
}

/// Use civil dates, since the clock may change in either direction.
List<DateTime?> monthCells(DateTime month, int firstWeekday) {
  final first = DateTime(month.year, month.month);
  final offset = (first.weekday - firstWeekday) % 7;
  final count = DateTime(month.year, month.month + 1, 0).day;
  return [
    for (var i = 0; i < ((offset + count + 6) ~/ 7) * 7; i++)
      i < offset || i >= offset + count ? null : DateTime(month.year, month.month, i - offset + 1),
  ];
}
