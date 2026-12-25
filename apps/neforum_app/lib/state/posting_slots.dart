import 'package:neforum_core/neforum_core.dart';

/// 1.5: a time of day and the weekdays (1 Monday to 7 Sunday) it repeats on.
/// Slots only suggest a time: nothing posts or moves by itself.
class PostingSlot {
  const PostingSlot(this.hour, this.minute, this.weekdays);
  final int hour;
  final int minute;
  final Set<int> weekdays;

  static final _form = RegExp(r'^([01]\d|2[0-3]):([0-5]\d) ([1-7]{1,7})$');

  /// Reads "09:00 135". Null for anything else, so a setting written by a
  /// newer version is skipped rather than guessed at.
  static PostingSlot? parse(String s) {
    final m = _form.firstMatch(s);
    return m == null ? null : PostingSlot(int.parse(m[1]!), int.parse(m[2]!), {for (final d in m[3]!.split('')) int.parse(d)});
  }

  @override
  String toString() => '${'$hour'.padLeft(2, '0')}:${'$minute'.padLeft(2, '0')} ${(weekdays.toList()..sort()).join()}';
}

List<PostingSlot> parsePostingSlots(List<String> saved) => [for (final s in saved) ?PostingSlot.parse(s)];

/// The minutes at which a scheduled post goes to a network, without the post
/// [exceptId] (the one being moved).
Set<int> takenMinutes(Iterable<Post> posts, {String? exceptId}) => {
      for (final p in posts)
        if (p.id != exceptId && p.status == PostStatus.scheduled) ...{
          if (p.scheduledAt case final at?) _minute(at),
          for (final t in p.targets)
            if (!t.isDone)
              if (p.dueAtFor(t) case final at?) _minute(at),
        },
    };

int _minute(DateTime at) => at.millisecondsSinceEpoch ~/ Duration.millisecondsPerMinute;

/// The free slots of [day] that can still be scheduled, in order. A time the
/// clocks skip that day is left out.
List<DateTime> freeSlotsOn(DateTime day, List<PostingSlot> slots, Set<int> taken, DateTime now, {LocalZone zone = const LocalZone()}) {
  final weekday = DateTime.utc(day.year, day.month, day.day).weekday;
  final out = <int, DateTime>{};
  for (final s in slots) {
    if (!s.weekdays.contains(weekday)) continue;
    final at = zone.momentOf(day.year, day.month, day.day, s.hour, s.minute);
    if (at.hour != s.hour || at.minute != s.minute) continue;
    if (scheduleTimeAccepted(at, now) && !taken.contains(_minute(at))) out[_minute(at)] = at;
  }
  return out.values.toList()..sort();
}

/// The first free slot from [now] on; null without slots, or when a year of
/// them is taken.
DateTime? nextFreeSlot(List<PostingSlot> slots, Set<int> taken, DateTime now, {LocalZone zone = const LocalZone()}) {
  if (slots.isEmpty) return null;
  for (var i = 0; i <= kScheduleHorizon.inDays; i++) {
    final d = DateTime.utc(now.year, now.month, now.day + i);
    final free = freeSlotsOn(d, slots, taken, now, zone: zone);
    if (free.isNotEmpty) return free.first;
  }
  return null;
}
