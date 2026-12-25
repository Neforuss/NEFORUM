import 'package:neforum_core/neforum_core.dart';

/// A post that was not moved, with the reason in words for the person.
/// Nothing was saved.
class MoveRefused implements Exception {
  const MoveRefused(this.message);
  final String message;

  @override
  String toString() => message;
}

/// How long after its time a post is taken to be going out right now. One that
/// is still there later was missed (this device was off) and may be moved.
const Duration kGoingOutNow = Duration(minutes: 2);

/// The clock on the wall at [at], as a UTC date: adding days to it keeps the
/// time of day when the clocks change in between.
DateTime _wall(DateTime at) {
  final t = at.toLocal();
  return DateTime.utc(t.year, t.month, t.day, t.hour, t.minute, t.second, t.millisecond, t.microsecond);
}

DateTime _shift(DateTime at, Duration by) {
  final t = _wall(at).add(by);
  return DateTime(t.year, t.month, t.day, t.hour, t.minute, t.second, t.millisecond, t.microsecond);
}

/// [at] moved by the days from [from] to [to], at the same time of day.
DateTime onOtherDay(DateTime at, DateTime from, DateTime to) =>
    _shift(at, DateTime.utc(to.year, to.month, to.day).difference(DateTime.utc(from.year, from.month, from.day)));

/// [post] scheduled for [when]. With a different time per network every
/// network still to go moves by the same amount on the clock, so the next one
/// goes at [when] and the others keep their distance and time of day.
///
/// [from] is the time that becomes [when]: the post's own, unless taking copies
/// back from networks changed it since the person saw it.
Post rescheduledPost(Post post, DateTime when, DateTime now, {DateTime? from}) {
  final next = post.copyWith(status: PostStatus.scheduled, scheduledAt: when, updatedAt: now);
  // A draft has no time of its own, but its networks may still have theirs.
  final start = from ?? post.scheduledAt ?? post.nextDueAt;
  if (!post.schedulesEachTarget || start == null) return next;
  final by = _wall(when).difference(_wall(start));
  PostTarget moved(PostTarget t) {
    if (t.isDone) return t;
    // A retry goes by its last try (Post.nextDueAt) and ignores its own time.
    // Moved, it waits for the new time like a first try.
    final retry = t.status == TargetStatus.pending && t.attempts > 0;
    final at = retry ? t.lastAttemptAt ?? t.overrides.scheduledAt : t.overrides.scheduledAt;
    if (at == null) return t;
    // The next network goes at exactly [when], also in an hour that comes twice.
    final to = at.isAtSameMomentAs(start) ? when : _shift(at, by);
    return t.copyWith(overrides: t.overrides.copyWith(scheduledAt: to), attempts: retry ? 0 : null);
  }

  return next.copyWith(targets: [for (final t in post.targets) moved(t)]).withScheduleFromTargets();
}

bool _sameMoment(DateTime? a, DateTime? b) => a == null || b == null ? a == b : a.isAtSameMomentAs(b);

/// Whether [a] and [b] have the same networks at the same times. The post's own
/// time does not count: with a time per network it is only the next of them, and
/// changes whenever a network takes or returns its copy.
bool _sameTimes(Post a, Post b) =>
    a.targets.length == b.targets.length &&
    (a.targets.isEmpty ? _sameMoment(a.scheduledAt, b.scheduledAt) : a.targets.every((t) {
      final other = b.targetFor(t.accountId);
      return other != null && _sameMoment(a.dueAtFor(t), b.dueAtFor(other));
    }));

/// Saves [source], as the list showed it, at [when]; or throws [MoveRefused]
/// and keeps the schedule. The post is read again first: a second drop of the
/// same post, or one that went out meanwhile, must not put it back on the
/// schedule.
///
/// [busy] says that the post is being published or edited; [refresh] runs before
/// each look at it, to read what another process did. [release] takes back the
/// copies networks hold, after everything else allows the move; when it throws,
/// the times stay as they were.
Future<Post> moveSchedule(
  PostRepository posts,
  Post source,
  DateTime when, {
  required Clock now,
  required bool Function() busy,
  Future<void> Function()? refresh,
  Future<void> Function()? release,
}) async {
  /// The stored post at [when], or why it cannot go there.
  Future<({Post current, Post next})> check() async {
    await refresh?.call();
    final p = await posts.get(source.id);
    if (busy()) throw const MoveRefused('Finish editing or publishing this post first.');
    if (p == null || p.status != source.status || !_sameTimes(source, p) || (p.status != PostStatus.scheduled && p.status != PostStatus.draft)) {
      throw const MoveRefused('This post changed. Check its schedule.');
    }
    if (p.targets.isNotEmpty && p.targets.every((t) => t.isDone)) throw const MoveRefused('This post is already out.');
    final at = p.scheduledAt;
    final late = at == null || p.status != PostStatus.scheduled ? null : now().difference(at);
    if (late != null && !late.isNegative && late < kGoingOutNow) throw const MoveRefused('This post is going out now.');
    if (!scheduleTimeAccepted(when, now())) throw const MoveRefused('That time has passed.');
    final next = rescheduledPost(p, when, now(), from: source.scheduledAt);
    // A network whose own time would be in the past would go out at once.
    bool goes(PostTarget t) => t.status == TargetStatus.pending || t.isHeldByPlatform;
    if (next.targets.any((t) => goes(t) && !scheduleTimeAccepted(next.dueAtFor(t) ?? when, now()))) {
      throw const MoveRefused('That time has passed for one of its networks.');
    }
    return (current: p, next: next);
  }

  var checked = await check();
  if (source.targets.any((t) => !t.isDone && (checked.current.targetFor(t.accountId)?.isDone ?? false))) {
    throw const MoveRefused('This post changed. Check its schedule.');
  }
  if (checked.current.hasHeldTargets) {
    await release?.call();
    checked = await check();
    if (checked.current.hasHeldTargets) throw const MoveRefused('A network still holds this post.');
  }
  await posts.upsert(checked.next);
  return checked.next;
}