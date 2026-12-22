import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../brand/platform_brand.dart';
import '../../state/providers.dart';
import '../../theme/selection_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/badges.dart';
import '../../widgets/media_thumb.dart';
import '../../widgets/surfaces.dart';
import '../activity/time_format.dart';
import 'calendar_dates.dart';
import 'calendar_preview.dart';

class CalendarMonth extends StatelessWidget {
  const CalendarMonth({super.key, required this.month, required this.selected, required this.days, required this.onSelect, required this.onMonth});
  final DateTime month;
  final DateTime? selected;
  final Map<DateTime, List<CalendarEntry>> days;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<DateTime> onMonth;

  @override
  Widget build(BuildContext context) {
    final local = MaterialLocalizations.of(context);
    final first = local.firstDayOfWeekIndex;
    final cells = monthCells(month, first);
    final today = dayOf(DateTime.now());
    final nf = context.nf;
    // On a card, so it reads over a background picture.
    return NfCard(
      padding: const EdgeInsets.all(Space.sm),
      child: Column(children: [
        Row(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(local.formatMonthYear(month), style: context.text.titleMedium),
              ),
            ),
            IconButton(
              tooltip: 'Previous month',
              icon: const Icon(Icons.chevron_left),
              onPressed: () => onMonth(DateTime(month.year, month.month - 1)),
            ),
            TextButton(onPressed: () => onMonth(today), child: const Text('Today')),
            IconButton(tooltip: 'Next month', icon: const Icon(Icons.chevron_right), onPressed: () => onMonth(DateTime(month.year, month.month + 1))),
          ],
        ),
        Table(
          defaultVerticalAlignment: TableCellVerticalAlignment.intrinsicHeight,
          border: TableBorder.all(color: nf.hairline),
          children: [
            TableRow(
              children: [
                for (var i = 0; i < 7; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: Space.sm),
                    child: Text(local.narrowWeekdays[(first + i) % 7], textAlign: TextAlign.center, style: context.text.labelSmall),
                  ),
              ],
            ),
            for (var start = 0; start < cells.length; start += 7)
              TableRow(
                children: [
                  for (final date in cells.skip(start).take(7))
                    if (date == null)
                      const SizedBox.shrink()
                    else
                      _CalendarDay(
                        date: date,
                        today: today,
                        selected: selected == date,
                        entries: days[date] ?? const [],
                        onTap: () => onSelect(date),
                      ),
                ],
              ),
          ],
        ),
      ]),
    );
  }
}

class _CalendarDay extends StatelessWidget {
  const _CalendarDay({required this.date, required this.today, required this.selected, required this.entries, required this.onTap});
  final DateTime date, today;
  final bool selected;
  final List<CalendarEntry> entries;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final compact = context.isCompact;
    final fg = selected
        ? nf.onSelectedFill
        : date.isBefore(today)
        ? nf.textMuted
        : date == today
        ? nf.accent
        : nf.text;
    return Material(
      color: selected
          ? nf.selectedFill
          : date.isBefore(today)
          ? nf.surfaceSunken
          : nf.surface,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: compact ? 48 : 76),
          child: Padding(
            padding: const EdgeInsets.all(Space.xs),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (selected) Icon(Icons.check, size: 12, color: fg),
                      Text(
                        '${date.day}',
                        style: context.text.labelMedium?.copyWith(color: fg, fontWeight: date == today ? FontWeight.bold : null),
                      ),
                    ],
                  ),
                ),
                if (compact && entries.isNotEmpty)
                  Text(
                    '${entries.length}',
                    textAlign: TextAlign.center,
                    style: context.text.labelSmall?.copyWith(color: selected || date.isBefore(today) ? fg : nf.accent),
                  )
                else if (!compact) ...[
                  for (final entry in entries.take(2)) _MonthPost(entry),
                  if (entries.length > 2)
                    Text(
                      '+${entries.length - 2}',
                      textAlign: TextAlign.center,
                      style: context.text.labelMedium?.copyWith(color: fg),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MonthPost extends ConsumerWidget {
  const _MonthPost(this.entry);
  final CalendarEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = entry.post;
    final nf = context.nf;
    final (label, tone, _) = postStatusStyleOf(p);
    final words = p.text.trim().isEmpty ? p.title ?? 'Media' : p.text.trim();
    final time = TimeFormatting.of(context, ref).clock(entry.time);
    return Padding(
      padding: const EdgeInsets.only(top: Space.xs),
      child: Material(
        color: nf.surfaceRaised,
        borderRadius: Radii.rXs,
        child: InkWell(
          borderRadius: Radii.rXs,
          onTap: () => showCalendarPreview(context, ref, p),
          child: Padding(
            padding: const EdgeInsets.all(Space.xs),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(time, style: context.text.labelSmall),
                ),
                if (p.media.firstOrNull?.isAudio ?? false)
                  Icon(Icons.graphic_eq_rounded, size: 20, color: nf.accent)
                else if (p.media.isNotEmpty)
                  Align(alignment: AlignmentDirectional.centerStart, child: MediaThumb(p.media.first, size: 28, showAltTag: false)),
                Text(words, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.bodySmall),
                Wrap(
                  spacing: Space.xxs,
                  runSpacing: Space.xxs,
                  children: [
                    for (final target in entry.targets)
                      if (ref.watch(accountByIdProvider(target.accountId)) case final a?) PlatformTile(a.platformId, size: 14),
                  ],
                ),
                const SizedBox(height: Space.xs),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: StatusPill(label, tone: tone, dense: true),
                ),
                if (entry.multipleDays) Text('Multi-day', style: context.text.labelSmall),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
