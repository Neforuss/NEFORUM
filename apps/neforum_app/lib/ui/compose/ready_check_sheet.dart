import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../platform/storage.dart';
import '../../state/composer.dart';
import '../../state/providers.dart';
import '../../state/ready_check.dart';
import '../../state/sign_in_risks.dart';
import '../../theme/tokens.dart';
import '../router.dart';
import 'customize_sheet.dart';
import 'media_tray.dart';

/// What the person chose on the ready check.
enum ReadyDecision {
  /// Leave the post as it is.
  back,

  /// Send every selected network, warnings included.
  anyway,

  /// Leave out the networks that cannot go, send the rest.
  rest,
}

/// Problems of the post as it stands. Clean when it is ready.
Future<ReadyCheck> readReadyCheck(WidgetRef ref) async {
  final storage = ref.read(servicesProvider).storage;
  final attached = [for (final m in ref.read(composerProvider).media) if (!m.generated) m];
  final readable = await Future.wait([for (final m in attached) canReadMedia(storage, m.path)]);
  if (!ref.context.mounted) return const ReadyCheck([]);
  // Everything else is read after the files, so it is the post as it is now.
  final c = ref.read(composerProvider);
  final still = {for (final m in c.media) m.id};
  return collectReadyCheck(
    previews: ref.read(composerPreviewsProvider),
    risks: ref.read(composerSignInRisksProvider),
    missingFiles: [for (final (i, m) in attached.indexed) if (!readable[i] && still.contains(m.id)) m],
    scheduling: c.scheduledAt != null,
  );
}

/// Shows the problems: a sheet on a phone, a dialog elsewhere. A clean post
/// never opens this.
Future<ReadyDecision> showReadyCheck(BuildContext context, WidgetRef ref, ReadyCheck check, {required bool scheduling}) async {
  ReadyProblem? fix;
  Widget sheet(BuildContext route) => ReadyCheckSheet(
        check: check,
        scheduling: scheduling,
        onDecision: (d) => Navigator.pop(route, d),
        onFix: (p) {
          fix = p;
          Navigator.pop(route, ReadyDecision.back);
        },
      );
  final result = context.isCompact
      ? await showModalBottomSheet<ReadyDecision>(context: context, isScrollControlled: true, useSafeArea: true, builder: sheet)
      : await showDialog<ReadyDecision>(
          context: context,
          builder: (route) => Dialog(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480, maxHeight: 640), child: sheet(route))),
        );
  final problem = fix;
  // Not awaited: Post is free again while the person fixes the problem.
  if (problem != null && context.mounted) unawaited(_fix(context, ref, problem));
  return result ?? ReadyDecision.back;
}

Future<void> _fix(BuildContext context, WidgetRef ref, ReadyProblem p) async {
  switch (p.fix) {
    case ReadyFix.signIn:
      context.go(kSignInsPath);
    case ReadyFix.accounts:
      context.go(AppSection.accounts.path);
    case ReadyFix.settings:
      context.go(AppSection.settings.path);
    case ReadyFix.media:
      final missing = p.mediaId;
      await (missing == null ? pickAndAttachMedia(context, ref) : _replaceMedia(context, ref, missing));
    case ReadyFix.customize:
      final preview = ref.read(composerPreviewsProvider).where((x) => x.account.id == p.accountId).firstOrNull;
      if (preview != null) await showCustomizeSheet(context, preview);
    case ReadyFix.compose:
      break;
  }
}

/// Picks a file for the place of the missing [mediaId]. The missing one goes
/// only once there is another: closing the picker changes nothing.
Future<void> _replaceMedia(BuildContext context, WidgetRef ref, String mediaId) async {
  final before = ref.read(composerProvider);
  final part = before.partOfMedia(mediaId);
  final place = before.mediaOfPart(part).indexWhere((m) => m.id == mediaId);
  final had = {for (final m in before.media) m.id};
  await pickAndAttachMedia(context, ref, part: part);
  if (!context.mounted || place < 0) return;
  final own = ref.read(composerProvider).mediaOfPart(part);
  final added = own.where((m) => !had.contains(m.id)).length;
  if (added == 0) return;
  final notifier = ref.read(composerProvider.notifier)..removeMedia(mediaId);
  // The new files are last; bring them to where the missing one was.
  final first = own.length - 1 - added;
  for (var i = 0; i < added; i++) {
    notifier.moveMediaInPart(part, first + i, place + i);
  }
}

/// One line per problem, each with its Fix.
class ReadyCheckSheet extends StatelessWidget {
  const ReadyCheckSheet({super.key, required this.check, required this.scheduling, required this.onDecision, required this.onFix});

  final ReadyCheck check;
  final bool scheduling;
  final ValueChanged<ReadyDecision> onDecision;
  final ValueChanged<ReadyProblem> onFix;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return Padding(
      padding: const EdgeInsets.all(Space.xl),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(scheduling ? 'Check before scheduling' : 'Check before posting', style: context.text.titleLarge),
        const SizedBox(height: Space.md),
        Flexible(
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: check.problems.length,
            separatorBuilder: (_, _) => Divider(height: 1, color: nf.hairline),
            itemBuilder: (context, i) {
              final p = check.problems[i];
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.sm),
                child: Row(children: [
                  Icon(p.warning ? Icons.warning_amber_rounded : Icons.error_outline_rounded, size: 18, color: p.warning ? nf.warning : nf.danger),
                  const SizedBox(width: Space.md),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p.accountLabel, style: context.text.labelMedium?.copyWith(color: nf.textMuted)),
                      Text(p.line, style: context.text.bodyMedium),
                    ]),
                  ),
                  const SizedBox(width: Space.sm),
                  TextButton(onPressed: () => onFix(p), child: Text('Fix', semanticsLabel: 'Fix ${p.accountLabel}')),
                ]),
              );
            },
          ),
        ),
        const SizedBox(height: Space.lg),
        Wrap(spacing: Space.sm, runSpacing: Space.sm, alignment: WrapAlignment.end, children: [
          TextButton(onPressed: () => onDecision(ReadyDecision.back), child: const Text('Go back')),
          if (check.canPostTheRest)
            FilledButton(onPressed: () => onDecision(ReadyDecision.rest), child: Text(scheduling ? 'Schedule the rest' : 'Post the rest')),
          if (check.onlyWarnings)
            FilledButton(onPressed: () => onDecision(ReadyDecision.anyway), child: Text(scheduling ? 'Schedule anyway' : 'Post anyway')),
        ]),
      ]),
    );
  }
}
