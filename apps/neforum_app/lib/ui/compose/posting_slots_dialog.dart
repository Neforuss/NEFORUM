import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../state/posting_slots.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../widgets/buttons.dart';

/// 1.5: the times the person likes to post at, for "Next free slot".
Future<void> showPostingSlots(BuildContext context) => showDialog<void>(context: context, builder: (_) => const _PostingSlotsDialog());

class _PostingSlotsDialog extends ConsumerWidget {
  const _PostingSlotsDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final slots = parsePostingSlots(ref.watch(settingsProvider.select((s) => s.postingSlots)));
    final first = MaterialLocalizations.of(context).firstDayOfWeekIndex;
    // 7 January 2024 was a Sunday: weekday names in the device's order.
    final days = [for (var i = 0; i < 7; i++) DateTime(2024, 1, 7 + (first + i) % 7)];
    String clock(PostingSlot s) => TimeOfDay(hour: s.hour, minute: s.minute).format(context);
    Future<void> save(List<PostingSlot> next) {
      next.sort((a, b) => (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute));
      return ref.read(settingsProvider.notifier).update((x) => x.copyWith(postingSlots: [for (final s in next) '$s']));
    }

    Future<void> add() async {
      final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 9, minute: 0));
      if (t == null || slots.any((s) => s.hour == t.hour && s.minute == t.minute)) return;
      await save([...slots, PostingSlot(t.hour, t.minute, const {1, 2, 3, 4, 5, 6, 7})]);
    }

    return AlertDialog(
      title: const Text('Time slots'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('Times you like to post. Nothing posts by itself.', style: context.text.bodySmall),
            for (final (i, s) in slots.indexed) ...[
              const SizedBox(height: Space.md),
              Row(children: [
                Expanded(child: Text(clock(s), style: context.text.titleSmall)),
                ToolButton(
                  icon: Icons.delete_outline_rounded,
                  size: 48,
                  tooltip: 'Remove ${clock(s)}',
                  onPressed: () => save([...slots]..removeAt(i)),
                ),
              ]),
              Wrap(spacing: Space.xs, runSpacing: Space.xs, children: [
                for (final d in days)
                  FilterChip(
                    label: Text(DateFormat.E().format(d)),
                    showCheckmark: false,
                    selected: s.weekdays.contains(d.weekday),
                    // The last day stays: a time without days is removed instead.
                    onSelected: s.weekdays.length == 1 && s.weekdays.contains(d.weekday)
                        ? null
                        : (on) => save([...slots]..[i] = PostingSlot(s.hour, s.minute, on ? {...s.weekdays, d.weekday} : ({...s.weekdays}..remove(d.weekday)))),
                  ),
              ]),
            ],
            const SizedBox(height: Space.md),
            OutlinedButton.icon(onPressed: add, icon: const Icon(Icons.add_rounded, size: 18), label: const Text('Add a time')),
          ]),
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Done'))],
    );
  }
}
