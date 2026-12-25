import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:neforum_core/neforum_core.dart' hide Visibility;

import '../../platform/env.dart';
import '../../state/composer.dart';
import '../../state/posting_slots.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../widgets/buttons.dart';
import '../../widgets/layout.dart';
import '../../widgets/post_card.dart';
import '../accounts/sign_in_risk_notes.dart';
import '../activity/time_format.dart';
import '../compose/open_in_composer.dart';
import '../router.dart';
import 'calendar_dates.dart';
import 'calendar_month.dart';
import 'calendar_preview.dart';
import 'post_menu.dart';

void _editPost(BuildContext context, WidgetRef ref, Post post) {
  openPostInComposer(context, ref, post);
  context.go(AppSection.compose.path);
}

/// Scheduled posts on a timeline, plus drafts.
class QueueScreen extends ConsumerStatefulWidget {
  const QueueScreen({super.key});

  @override
  ConsumerState<QueueScreen> createState() => _QueueScreenState();
}

class _QueueScreenState extends ConsumerState<QueueScreen> {
  DateTime _month = dayOf(DateTime.now());
  DateTime? _selectedDay;
  String? _highlight;
  Uri? _location;
  Timer? _timer;
  final _focus = GlobalKey();
  bool _starting = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (GoRouter.maybeOf(context) == null) return;
    final uri = GoRouterState.of(context).uri;
    if (uri == _location) return;
    _location = uri;
    final at = DateTime.tryParse(uri.queryParameters['day'] ?? '');
    if (at == null) return;
    _selectedDay = _month = dayOf(at);
    _highlight = uri.queryParameters['post'];
    _timer?.cancel();
    _timer = null;
  }

  /// Starts a post on [day], at [at] or the day's first free slot, else 9:00.
  Future<void> _startDay(DateTime day, {DateTime? at}) async {
    if (_starting) return;
    _starting = true;
    try {
      final draft = ref.read(composerProvider);
      if (draft.hasContent || draft.editingPostId != null || draft.scheduledAt != null) {
        // Saving edits to a scheduled post as a draft would cancel its run.
        final id = draft.editingPostId;
        if (id != null && ref.read(postByIdProvider(id))?.status != PostStatus.draft) {
          showToast(context, 'Finish editing your post first');
          return;
        }
        final ok = await confirmDialog(
          context,
          title: 'Save your draft?',
          message: 'Keep your work before starting a new post.',
          confirmLabel: 'Save and start',
        );
        if (!ok || !mounted || !identical(draft, ref.read(composerProvider))) return;
        final saved = await guardHeldCopies(context, ref.read(postActionsProvider).saveDraft);
        if (saved == null || !mounted) return;
        if (!identical(ref.read(composerProvider), draft)) {
          showToast(context, 'Draft saved. Check your latest changes.');
          return;
        }
      }
      ref.read(composerProvider.notifier)
        ..reset()
        ..setSchedule(at ?? _freeSlots(day).firstOrNull ?? DateTime(day.year, day.month, day.day, 9));
      context.go(AppSection.compose.path);
    } on Object {
      if (mounted) showToast(context, 'Could not start a new post');
    } finally {
      _starting = false;
    }
  }

  List<DateTime> _freeSlots(DateTime day) => freeSlotsOn(
        day,
        parsePostingSlots(ref.read(settingsProvider).postingSlots),
        takenMinutes(ref.read(postListProvider)),
        DateTime.now(),
      );

  /// A post dropped on [day] keeps its time of day; every network still to go
  /// moves by the same number of days.
  Future<void> _move(CalendarEntry entry, DateTime day) async {
    final post = entry.post;
    final from = post.scheduledAt;
    if (from == null) return;
    final actions = ref.read(postActionsProvider);
    final Post? moved;
    try {
      moved = await reschedulePost(context, ref, post, onOtherDay(from, dayOf(entry.time), day));
    } on Object catch (e) {
      debugPrint('Could not move ${post.id}: $e');
      if (mounted) showToast(context, 'Could not move this post', icon: Icons.error_outline_rounded);
      return;
    }
    if (moved == null || !mounted) return;
    final now = moved;
    showToast(
      context,
      // The dropped card's own time: with a time per network the post's is the first of them.
      'Moved to ${TimeFormatting.from(ref.read(settingsProvider), context).scheduled(onOtherDay(entry.time, dayOf(entry.time), day))}',
      icon: Icons.event_available_rounded,
      actionLabel: 'Undo',
      onAction: () async {
        try {
          // The toast outlives this page: Undo works from the next one too.
          if (!mounted) {
            await actions.reschedule(now, from);
          } else {
            await guardHeldCopies(context, () => actions.reschedule(now, from));
          }
        } on Object catch (e) {
          debugPrint('Could not move ${post.id} back: $e');
          if (mounted) showToast(context, 'Could not move this post', icon: Icons.error_outline_rounded);
        }
      },
    );
  }

  void _select(DateTime date) {
    setState(() {
      _month = date;
      _selectedDay = date;
      _highlight = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final scheduled = ref.watch(scheduledPostsProvider);
    final drafts = ref.watch(draftPostsProvider);
    final days = calendarDays(ref.watch(postListProvider));
    final today = dayOf(DateTime.now());
    final selected = _selectedDay;
    final dates = days.keys.where((d) => selected == null ? days[d]!.any((e) => e.post.status == PostStatus.scheduled) : d == selected).toList()
      ..sort();
    ref.watch(settingsProvider.select((s) => s.postingSlots));
    final free = selected == null ? const <DateTime>[] : _freeSlots(selected);
    final calendar = CalendarMonth(
      month: _month,
      selected: selected,
      days: days,
      onMove: _move,
      // Another month shows its days; only Today also picks one.
      onMonth: (date) => date == today
          ? _select(date)
          : setState(() {
              _month = date;
              _selectedDay = _highlight = null;
            }),
      onSelect: (day) {
        if (day.isAfter(today) && !days.containsKey(day)) {
          _startDay(day);
        } else {
          _select(day);
        }
      },
    );
    final agenda = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (selected != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => setState(() {
                _selectedDay = null;
                _highlight = null;
              }),
              style: TextButton.styleFrom(foregroundColor: nf.text),
              icon: const Icon(Icons.list),
              label: const Text('All scheduled'),
            ),
          ),
        if (dates.isEmpty)
          Padding(
            padding: const EdgeInsets.all(Space.md),
            child: Text(selected == null ? 'Nothing scheduled yet' : 'Nothing on ${DateFormat.MMMEd().format(selected)}'),
          ),
        for (final date in dates) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.sm),
            child: Text(DateFormat.MMMEd().format(date), style: context.text.titleMedium),
          ),
          for (final entry in days[date]!)
            if (selected != null || entry.post.status == PostStatus.scheduled) _row(entry),
        ],
        if (free.isNotEmpty)
          Wrap(spacing: Space.sm, runSpacing: Space.sm, children: [
            for (final at in free)
              OutlinedButton.icon(
                onPressed: () => _startDay(selected!, at: at),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(TimeFormatting.of(context, ref).clock(at)),
              ),
          ]),
      ],
    );
    void newPost() {
      startNewPostInComposer(context, ref);
      context.go(AppSection.compose.path);
    }

    return PageBody(
      children: [
        PageHeader(
          eyebrow: 'Queue',
          title: "What's coming up",
          subtitle: '${scheduled.length} scheduled / ${drafts.length} ${drafts.length == 1 ? 'draft' : 'drafts'}',
          actions: [PrimaryAction(label: 'New post', icon: Icons.add_rounded, onPressed: newPost, compact: true)],
        ),
        const SizedBox(height: Space.sm),
        Text(_howItWorks(), style: context.text.bodySmall?.copyWith(color: nf.textMuted)),
        const SizedBox(height: Space.lg),
        if (context.isCompact) ...[
          calendar,
          const SizedBox(height: Space.md),
          agenda,
        ] else
          LayoutBuilder(
            builder: (context, c) => Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: calendar),
                const SizedBox(width: Space.md),
                SizedBox(width: (c.maxWidth * .34).clamp(280.0, 420.0), child: agenda),
              ],
            ),
          ),
        if (drafts.isNotEmpty) ...[
          const SizedBox(height: Space.lg),
          SectionHeader('Drafts', subtitle: 'Saved but not scheduled.', icon: Icons.inventory_2_outlined),
          const SizedBox(height: Space.md),
          ResponsiveGrid(
            minItemWidth: 360,
            maxColumns: 2,
            spacing: Space.md,
            children: [for (final p in drafts) PostCard(post: p, onTap: () => _editPost(context, ref, p), actions: postMenuActions(context, ref, p))],
          ),
        ],
      ],
    );
  }

  Widget _row(CalendarEntry entry) {
    final post = entry.post;
    final highlight = _highlight == post.id && _selectedDay == dayOf(entry.time);
    if (highlight && _timer == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _focus.currentContext;
        if (!mounted || target == null || _timer != null) return;
        Scrollable.ensureVisible(target, alignment: 0.35, duration: context.motion(Motion.medium));
        _timer = Timer(const Duration(seconds: 3), () {
          if (mounted) setState(() => _highlight = null);
        });
      });
    }
    final risks = post.status == PostStatus.scheduled ? watchPostSignInRisks(ref, post) : null;
    return AnimatedContainer(
      key: highlight ? _focus : ValueKey('${post.id}-${entry.time}'),
      duration: context.motion(Motion.fast),
      margin: const EdgeInsets.only(bottom: Space.sm),
      padding: const EdgeInsets.all(Space.xxs),
      decoration: BoxDecoration(borderRadius: Radii.rLg, color: highlight ? context.nf.accent : context.nf.surfaceSunken),
      child: PostCard(
        post: post,
        showTime: false,
        onTap: () => showCalendarPreview(context, ref, post),
        actions: postMenuActions(context, ref, post),
        footer: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              [TimeFormatting.of(context, ref).clock(entry.time), if (entry.multipleDays) 'Same post on multiple days'].join(' / '),
              style: context.text.labelSmall,
            ),
            if (risks != null && risks.isNotEmpty) SignInRiskNotes(risks),
          ],
        ),
      ),
    );
  }

  static String _howItWorks() {
    if (Env.isIOS) return "On iPhone you'll get a notification at the scheduled time; tap it to publish.";
    if (Env.isAndroid) return 'Posts go out in the background within a few minutes of their time.';
    if (Env.isDesktop) return 'Keep NEFORUM running (it lives in the tray) and posts go out on time.';
    return 'Scheduled posts go out from the installed app on your phone or computer.';
  }
}
