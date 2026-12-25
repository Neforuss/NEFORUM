import 'package:flutter/foundation.dart';
import 'package:neforum_core/neforum_core.dart' hide Visibility;

import 'sign_in_risks.dart';

/// Where Fix takes the person.
enum ReadyFix {
  /// The network's customize sheet: destination, text, files to include.
  customize,

  /// Sign-ins, to reconnect.
  signIn,

  /// Accounts, to switch one back on.
  accounts,

  /// The picker: attach a file, or replace the missing one.
  media,

  /// Settings, for the media host.
  settings,

  /// The composer itself: a poll or the artwork details.
  compose,
}

/// One problem worth stopping for. Fine networks are never listed.
@immutable
class ReadyProblem {
  const ReadyProblem({
    required this.accountId,
    required this.accountLabel,
    required this.line,
    required this.warning,
    required this.fix,
    this.mediaId,
  });

  /// Empty when the problem is the post's files, not one account.
  final String accountId;
  final String accountLabel;
  final String line;

  /// A warning can still go out with Post anyway. An error cannot.
  final bool warning;
  final ReadyFix fix;

  /// The missing file, when that is the problem.
  final String? mediaId;
}

/// What the ready check found, from the composer's previews, sign-in risks
/// and files. Not a second set of posting rules.
@immutable
class ReadyCheck {
  const ReadyCheck(this.problems, {this.accountIds = const {}});
  final List<ReadyProblem> problems;

  /// The switched-on accounts the post goes to.
  final Set<String> accountIds;

  bool get isClean => problems.isEmpty;
  bool get onlyWarnings => problems.isNotEmpty && problems.every((p) => p.warning);

  /// Accounts that cannot go out as the post stands.
  Set<String> get blockedIds => {for (final p in problems) if (!p.warning && p.accountId.isNotEmpty) p.accountId};

  /// The blocked accounts can be left out and the rest sent. Never with a
  /// missing file, which belongs to the whole post, nor when nothing is left.
  bool get canPostTheRest =>
      blockedIds.isNotEmpty && !problems.any((p) => !p.warning && p.accountId.isEmpty) && accountIds.difference(blockedIds).isNotEmpty;
}

/// Problems from live previews, sign-in risks and [missingFiles].
///
/// With [scheduling], a sign-in problem is a warning: there is time to
/// reconnect before the post is due. Posting now it is an error, unless the
/// end of the sign-in is only a guess.
ReadyCheck collectReadyCheck({
  required List<TargetPreview> previews,
  required List<SignInRisk> risks,
  List<MediaAttachment> missingFiles = const [],
  bool scheduling = false,
}) {
  final problems = <ReadyProblem>[
    for (final m in missingFiles)
      ReadyProblem(
        accountId: '',
        accountLabel: m.fileName ?? 'A photo or video',
        line: 'File is missing or cannot be read',
        warning: false,
        fix: ReadyFix.media,
        mediaId: m.id,
      ),
  ];
  final labels = {for (final p in previews) p.account.id: _label(p, previews)};
  for (final p in previews) {
    if (!p.account.enabled) continue;
    for (final i in p.issues) {
      // A hand-off is one post: the files that do not fit are left out, which
      // the resolver reports as a warning.
      final leftOut = i.code == 'media.left_out' && p.account.tier == PlatformTier.handoff;
      if (i.severity != IssueSeverity.error && !leftOut) continue;
      problems.add(ReadyProblem(
        accountId: p.account.id,
        accountLabel: labels[p.account.id]!,
        line: i.message,
        warning: leftOut,
        fix: readyFixFor(i),
      ));
    }
  }
  for (final r in risks) {
    final line = _signInLine(r, scheduling: scheduling);
    if (line == null) continue;
    problems.add(ReadyProblem(
      accountId: r.accountId,
      accountLabel: labels[r.accountId] ?? r.network,
      line: line,
      warning: scheduling || r.probable,
      fix: switch (r.kind) {
        SignInRiskKind.accountOff || SignInRiskKind.accountRemoved => ReadyFix.accounts,
        _ => ReadyFix.signIn,
      },
    ));
  }
  return ReadyCheck(problems, accountIds: {for (final p in previews) if (p.account.enabled) p.account.id});
}

/// The network, and which account when the post goes to two on it.
String _label(TargetPreview p, List<TargetPreview> all) {
  final name = p.descriptor.name;
  if (all.where((x) => x.descriptor.id == p.descriptor.id).length < 2) return name;
  return '$name, ${p.account.handle ?? p.account.displayName}';
}

/// The risk in one short line, or null when it is no reason to stop.
String? _signInLine(SignInRisk r, {required bool scheduling}) => switch (r.kind) {
      SignInRiskKind.ended => r.probable ? 'Sign-in has probably ended' : 'Sign-in has ended',
      SignInRiskKind.refused => 'Sign-in was refused',
      SignInRiskKind.endsFirst ||
      SignInRiskKind.renewalEndsFirst ||
      SignInRiskKind.deadlineFirst ||
      SignInRiskKind.handOverEndsFirst =>
        'Sign-in ends before this post',
      SignInRiskKind.idle => 'Sign-in may end before this post',
      // Posting now skips it, as the count on the Post button shows.
      SignInRiskKind.accountOff => scheduling ? 'Switched off, so this post skips it' : null,
      SignInRiskKind.accountRemoved => scheduling ? 'No longer connected' : null,
      SignInRiskKind.heldEndsFirst => null,
    };

/// Codes solved by attaching a file. Other media problems are solved by
/// choosing which files the network gets.
const _needsFile = {'media.required', 'art.media_required', 'youtube.video_required', 'facebook.story_media'};

/// The place where [i] can be solved.
@visibleForTesting
ReadyFix readyFixFor(ValidationIssue i) {
  final code = i.code;
  if (_needsFile.contains(code)) return ReadyFix.media;
  if (code == 'media.host_missing' || code == 'media.audio_host_missing') return ReadyFix.settings;
  // Chosen or stored when connecting, so only reconnecting changes them.
  if (code.startsWith('account.') || code == 'pinterest.no_board' || code == 'nostr.no_relays') return ReadyFix.signIn;
  if (i.field == 'poll' || i.field == 'artwork' || code == 'art.not_artwork') return ReadyFix.compose;
  return ReadyFix.customize;
}
