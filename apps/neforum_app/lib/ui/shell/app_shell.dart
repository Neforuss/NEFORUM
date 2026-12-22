import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:neforum_core/neforum_core.dart' hide Visibility;
import 'package:url_launcher/url_launcher.dart';

import '../../brand/neforum_logo.dart';
import '../../platform/desktop.dart';
import '../../platform/env.dart';
import '../../platform/files_app_folder.dart';
import '../../platform/notification_access.dart';
import '../../platform/notifications.dart';
import '../../platform/secure_secret_store.dart';
import '../../platform/ui_bridge.dart';
import '../../platform/update_check.dart';
import '../../state/composer.dart';
import '../../state/composer_draft.dart';
import '../../state/incoming_share.dart';
import '../../state/notification_state.dart';
import '../../state/providers.dart';
import '../../state/publish_run_keeper.dart';
import '../../state/publish_result_notices.dart';
import '../../state/publish_run_session.dart';
import '../../state/scheduler.dart';
import '../../state/settings.dart' show NavigationChromeStyle;
import '../../state/update_checks.dart';
import '../../theme/tokens.dart';
import '../../widgets/account_avatar.dart';
import '../../widgets/buttons.dart';
import '../accounts/sign_in_banner.dart';
import '../../widgets/layout.dart';
import '../compose/open_in_composer.dart';
import '../handoff/handoff_sheet.dart';
import '../queue/post_menu.dart';
import '../root.dart';
import '../router.dart';
import '../settings/sync_section.dart';
import 'app_backdrop.dart';
import 'first_start_sync.dart';
import '../settings/updates_section.dart';
import 'nav_input.dart';
import 'notification_prompt.dart';
import 'paste_code_dialog.dart';
import 'see_through_chrome.dart';

/// Adaptive frame around the five sections: sidebar on wide windows, an
/// icon rail on medium ones, a bottom bar on phones.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  StreamSubscription<NotificationIntent>? _intentSub;
  bool _incomingFirstStartSettled = false;
  bool _incomingFlushing = false;
  late final AppLifecycleListener _publishWindow;

  /// Back from the OS's settings (or anywhere): what the OS says now.
  late final AppLifecycleListener _lifecycle;

  Future<void> _rereadNotifications() async {
    await ref.read(notificationAccessProvider.notifier).refresh();
    if (mounted) await showUnseenResultsIfAny(context, ref);
  }

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _rereadNotifications);
    // A run going on outside the app is told when the window comes and goes.
    _publishWindow = publishWindowListener(ref);
    UiBridge.instance = _ShellUiBridge();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(schedulerProvider).start();
      unawaited(ref.read(incomingShareProvider.notifier).takePending());
      _intentSub = NotificationService.instance.intents.listen(_onIntent);
      final launch = NotificationService.instance.launchIntent;
      if (launch != null) {
        NotificationService.instance.launchIntent = null;
        _onIntent(launch);
      }
      DesktopIntegration.instance.initTray(_onTray);
      // Linux: a desktop without a keyring is named at start, not at the
      // first post (see _KeyringBanner).
      if (Env.isLinux && !ref.read(isDemoProvider)) unawaited(SecureSecretStore.verifyAvailable());
      final updates = ref.read(updateCheckProvider.notifier);
      if (Env.isIOS) FilesAppFolder.listenForOpened(_takeOpenedSyncFile);
      // A sync file NEFORUM was opened with is that file's setup first; the
      // questions come after it, so they never stack on it.
      unawaited(() async {
        if (Env.isIOS) {
          try {
            await _takeOpenedSyncFile();
          } on Object catch (e) {
            debugPrint('Could not read the sync file NEFORUM was opened with: $e');
          }
        }
        if (mounted) await _askFirstStartQuestions();
        if (mounted) {
          _incomingFirstStartSettled = true;
          unawaited(_flushIncoming());
        }
      }());
      updates.start();
    });
  }

  /// One question at a time: on a new install, whether to join an existing
  /// sync first (it decides whether the accounts arrive; the join flow a
  /// shortcut opens finishes before the next question), then notifications
  /// (once, with the OS prompt only on Turn on), then update checks (asked
  /// once, then at most daily, never in the demo). Then what finished while
  /// NEFORUM was closed, when the OS could not say.
  Future<void> _askFirstStartQuestions() async {
    await offerSyncOnFirstStart(context, ref);
    if (!mounted) return;
    await askAboutNotificationsOnFirstLaunch(context, ref);
    if (!mounted) return;
    final updates = ref.read(updateCheckProvider.notifier);
    if (updates.applies && ref.read(settingsProvider).updateCheck == UpdateCheckMode.ask) {
      await askAboutUpdateChecks(context, ref);
    }
    if (mounted) await showUnseenResultsIfAny(context, ref);
  }

  /// A .neforumsync file tapped in the Files app: Settings > Sync with that
  /// file already chosen.
  Future<void> _takeOpenedSyncFile() async {
    final opened = await FilesAppFolder.takeOpened();
    if (opened == null || !mounted) return;
    _go(AppSection.settings);
    final bookmark = opened.bookmark;
    if (bookmark == null) {
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('That was a copy of the sync file'),
          content: const Text(
              'The app the file came from gave NEFORUM a copy, so changes could not go back to it. Open Settings > Sync > Set up, pick the '
              'cloud app, and use Choose the sync file to select NEFORUM.neforumsync there instead.'),
          actions: [FilledButton(onPressed: () => Navigator.of(c).pop(), child: const Text('OK'))],
        ),
      );
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (_) => SyncSetupDialog(opened: (bookmark: bookmark, name: opened.name, isFile: true)),
    );
  }

  @override
  void dispose() {
    _intentSub?.cancel();
    _lifecycle.dispose();
    _publishWindow.dispose();
    super.dispose();
  }


  void _go(AppSection s) {
    final i = AppSection.values.indexOf(s);
    widget.shell.goBranch(i, initialLocation: i == widget.shell.currentIndex);
  }

  Future<void> _onIntent(NotificationIntent intent) async {
    await DesktopIntegration.instance.showWindow();
    if (!mounted) return;
    switch (intent) {
      case OpenPostIntent(:final postId):
        context.go('${AppSection.activity.path}/post/$postId');
      case RunHandoffIntent(:final postId, :final accountId):
        context.go('${AppSection.activity.path}/post/$postId');
        await ref.read(postActionsProvider).runHandoff(postId, accountId);
      case PublishDueIntent(:final postId):
        context.go('${AppSection.activity.path}/post/$postId');
        // Only the networks this reminder is for; later ones get their own.
        await ref.read(postActionsProvider).publishExisting(postId, retryFailed: false, dueTargetsOnly: true);
      case OpenSignInsIntent():
        context.go(kSignInsPath);
      case RetryTargetIntent(:final postId, :final accountId):
        context.go('${AppSection.activity.path}/post/$postId');
        // The notification may be old: only a network still waiting for a retry.
        final post = await ref.read(servicesProvider).posts.get(postId);
        if (!notificationRetryAllowed(post, accountId) || ref.read(activePublishingProvider).containsKey(postId)) return;
        try {
          await ref.read(postActionsProvider).publishExisting(postId, accountIds: {accountId});
        } on Object catch (e) {
          // Activity shows the target's outcome.
          debugPrint('Retry from a notification stopped: $e');
        }
      case OpenLinkIntent(:final link):
        await launchUrl(link, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _onTray(TrayAction a) async {
    switch (a) {
      case TrayAction.show:
        await DesktopIntegration.instance.showWindow();
      case TrayAction.compose:
        await DesktopIntegration.instance.showWindow();
        if (!mounted) return;
        _newPost();
      case TrayAction.publishDue:
        await ref.read(schedulerProvider).runDue(interactive: true);
      case TrayAction.quit:
        await DesktopIntegration.instance.quit();
    }
  }

  void _newPost() {
    startNewPostInComposer(context, ref);
    _go(AppSection.compose);
  }

  Future<void> _flushIncoming() async {
    if (!mounted || !_incomingFirstStartSettled || _incomingFlushing) return;
    _incomingFlushing = true;
    try {
      final keeper = ref.read(composerDraftKeeperProvider);
      if (keeper != null) await keeper.restoration;
      if (!mounted) return;
      while (mounted) {
        final state = ref.read(incomingShareProvider);
        if (state.queue.isEmpty) return;
        final share = state.queue.first;
        var choice = IncomingShareChoice.add;
        final writing = ref.read(composerProvider);
        if (!isComposerBlank(writing)) {
          // Saving an open scheduled post as a draft would take it off the
          // schedule, so it cannot make room for a new post.
          final editing = writing.editingPostId;
          final canStartNew = editing == null || ref.read(postByIdProvider(editing))?.status == PostStatus.draft;
          final result = await showDialog<IncomingShareChoice>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              content: Text(canStartNew ? 'What should happen to this share?' : 'You are editing another post. Add this to it?'),
              actions: [
                if (!canStartNew) TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Cancel')),
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(IncomingShareChoice.add),
                  child: const Text('Add to this post'),
                ),
                if (canStartNew)
                  FilledButton(
                    onPressed: () => Navigator.of(dialogContext).pop(IncomingShareChoice.startNew),
                    child: const Text('Start a new post'),
                  ),
              ],
            ),
          );
          if (!mounted) return;
          if (result == null) {
            unawaited(ref.read(incomingShareProvider.notifier).discard(share));
            ref.read(incomingShareProvider.notifier).removeFirst();
            continue;
          }
          choice = result;
        }
        if (choice == IncomingShareChoice.startNew) {
          Post? saved;
          try {
            saved = await guardHeldCopies(context, ref.read(postActionsProvider).saveDraft);
          } on Object catch (e) {
            debugPrint('Could not save the draft before a share: $e');
            if (mounted) showToast(context, 'Could not save your draft', icon: Icons.warning_amber_rounded);
          }
          if (!mounted) return;
          if (saved == null) continue; // Ask again; nothing was replaced.
        }
        final skipped = await ref.read(incomingShareProvider.notifier).apply(share, choice);
        if (!mounted) return;
        ref.read(incomingShareProvider.notifier).removeFirst();
        _go(AppSection.compose);
        if (skipped.isNotEmpty) {
          showToast(context, 'Skipped ${skipped.join(', ')}', icon: Icons.warning_amber_rounded);
        }
      }
    } finally {
      _incomingFlushing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = context.width;
    final nf = context.nf;
    ref.listen(incomingShareProvider, (_, _) => unawaited(_flushIncoming()));
    ref.listen(publishKeepAliveRefusedProvider, (_, _) => showToast(context, kPublishKeepAliveRefused, icon: Icons.info_outline_rounded));
    // Keeps the post being written across restarts.
    ref.watch(composerDraftKeeperProvider);
    final demo = ref.watch(isDemoProvider);
    final scheduled = ref.watch(scheduledPostsProvider).length;
    final attention = ref.watch(needsAttentionProvider).length;
    final badges = <AppSection, int>{AppSection.queue: scheduled, AppSection.activity: attention};
    final current = AppSection.values[widget.shell.currentIndex];
    // Settings > Appearance > Background: the picture shows through the
    // page background; the cards keep their colors, and so does the
    // navigation unless it is see-through.
    final background = ref.watch(settingsProvider.select((s) => (path: s.backgroundImagePath, blur: s.backgroundBlur, dim: s.backgroundDim)));
    final page = background.path == null ? nf.bg : Colors.transparent;
    Widget framed(Widget scaffold) => AppBackdrop(imagePath: background.path, blur: background.blur, dim: background.dim, child: scaffold);
    // Settings > Appearance > Navigation bar > See-through: the picture (or
    // the page) shows through the sidebar, rail and tab bar.
    final seeThrough = ref.watch(settingsProvider.select((s) => s.navigationChrome == NavigationChromeStyle.transparent
        ? (opacity: s.navigationChromeOpacity, blur: s.navigationChromeBlur)
        : null));
    Widget chrome(ChromePlacement placement, double extent, Widget child) => seeThrough == null
        ? child
        : SeeThroughChrome(placement: placement, extent: extent, opacity: seeThrough.opacity, blur: seeThrough.blur, child: child);

    final body = Column(children: [
      if (demo) const _DemoBanner(),
      const _KeyringBanner(),
      const _NotificationsBanner(),
      const UpdateBanner(),
      const SignInBanner(),
      Expanded(child: widget.shell),
    ]);

    if (w < Breakpoints.compact) {
      return framed(Scaffold(
        backgroundColor: page,
        body: SafeArea(bottom: false, child: body),
        bottomNavigationBar: chrome(
          ChromePlacement.bottom,
          (NavigationBarTheme.of(context).height ?? 80) + MediaQuery.paddingOf(context).bottom,
          Container(
            decoration: BoxDecoration(color: nf.chrome, border: _chromeEdge(nf, top: true)),
            child: NavigationBar(
              selectedIndex: widget.shell.currentIndex,
              onDestinationSelected: (i) => _go(AppSection.values[i]),
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              destinations: [
                for (final s in AppSection.values)
                  NavigationDestination(
                    icon: _badged(Icon(s.icon), badges[s] ?? 0, s == AppSection.activity),
                    selectedIcon: _badged(Icon(s.selectedIcon), badges[s] ?? 0, s == AppSection.activity),
                    label: s.label,
                  ),
              ],
            ),
          ),
        ),
      ));
    }

    final expanded = w >= Breakpoints.expanded;
    return framed(Scaffold(
      backgroundColor: page,
      body: SafeArea(
        child: Row(children: [
          expanded
              ? chrome(ChromePlacement.side, _Sidebar.width, _Sidebar(current: current, badges: badges, onSelect: _go, onNewPost: _newPost))
              : chrome(ChromePlacement.side, _Rail.width, _Rail(current: current, badges: badges, onSelect: _go, onNewPost: _newPost)),
          Expanded(child: body),
        ]),
      ),
    ));
  }

  Widget _badged(Widget icon, int count, bool urgent) => _ChromeBadge(count: count, urgent: urgent, child: icon);
}

/// A count on a navigation icon: in [NfColors.chromeUrgent] when it needs the
/// user, otherwise in the chrome's content color (readable on every chrome
/// style).
class _ChromeBadge extends StatelessWidget {
  const _ChromeBadge({required this.count, required this.urgent, required this.child});

  final int count;
  final bool urgent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (count == 0) return child;
    final nf = context.nf;
    return Badge(
      label: Text('$count'),
      backgroundColor: urgent ? nf.chromeUrgent : nf.onChrome,
      // Opaque also on the see-through chrome.
      textColor: urgent ? nf.onChromeUrgent : nf.chrome.withValues(alpha: 1),
      child: child,
    );
  }
}

/// The line between the chrome and the page, when the chrome style has one:
/// right of the sidebar or rail, or along the [top] of the bottom bar.
///
/// It goes on a Container's decoration, which insets the child by the line's
/// width. The chrome's own opaque background (the NavigationBar's Material)
/// would otherwise paint over it.
Border? _chromeEdge(NfColors nf, {bool top = false}) {
  if (nf.chromeBorder.a == 0) return null;
  final side = BorderSide(color: nf.chromeBorder);
  return top ? Border(top: side) : Border(right: side);
}

// ---------------------------------------------------------------------------

class _Sidebar extends ConsumerWidget {
  const _Sidebar({required this.current, required this.badges, required this.onSelect, required this.onNewPost});

  final AppSection current;
  final Map<AppSection, int> badges;
  final ValueChanged<AppSection> onSelect;
  final VoidCallback onNewPost;

  static const double width = 264;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nf = context.nf;
    final dense = context.denseLayout;
    final accounts = ref.watch(accountListProvider);
    return Container(
      width: width,
      decoration: BoxDecoration(color: nf.chrome, border: _chromeEdge(nf)),
      padding: EdgeInsets.fromLTRB(Space.lg, dense ? Space.lg : Space.xxl, Space.lg, Space.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: Space.sm),
          child: NeforumWordmark(size: 32, showTagline: true, onChrome: true),
        ),
        SizedBox(height: dense ? Space.xxl : Space.x3),
        Row(children: [
          Expanded(child: PrimaryAction(label: 'New post', icon: Icons.add_rounded, onPressed: onNewPost, expand: true, onChrome: true, compact: dense)),
          const SizedBox(width: Space.xs),
          const _HistoryButtons(size: 36),
        ]),
        SizedBox(height: dense ? Space.lg : Space.xxl),
        for (final s in AppSection.values) ...[
          _NavItem(
            section: s,
            selected: s == current,
            badge: badges[s] ?? 0,
            urgent: s == AppSection.activity,
            onTap: () => onSelect(s),
          ),
          const SizedBox(height: Space.xxs),
        ],
        const Spacer(),
        if (accounts.isNotEmpty)
          _ConnectedSummary(accounts: accounts, onTap: () => onSelect(AppSection.accounts)),
        const SizedBox(height: Space.md),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.sm),
          child: Text('v$kAppVersion · Free & open source · GPL-3.0', style: context.text.bodySmall?.copyWith(color: nf.onChromeMuted, fontSize: 11)),
        ),
      ]),
    );
  }
}

/// Back and Forward through the pages visited, dimmed when there is nowhere
/// to go. On the navigation chrome, so they are there on every page.
class _HistoryButtons extends ConsumerWidget {
  const _HistoryButtons({required this.size});
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(navHistoryProvider);
    final keys = navShortcutLabels(desktop: Env.isDesktop);
    return ListenableBuilder(
      listenable: history,
      builder: (context, _) => Row(mainAxisSize: MainAxisSize.min, children: [
        ToolButton(
          icon: Icons.arrow_back_rounded,
          tooltip: keys == null ? 'Back' : 'Back (${keys.back})',
          semanticLabel: 'Back',
          size: size,
          onChrome: true,
          onPressed: history.canBack ? history.back : null,
        ),
        ToolButton(
          icon: Icons.arrow_forward_rounded,
          tooltip: keys == null ? 'Forward' : 'Forward (${keys.forward})',
          semanticLabel: 'Forward',
          size: size,
          onChrome: true,
          onPressed: history.canForward ? history.forward : null,
        ),
      ]),
    );
  }
}

class _NavItem extends StatefulWidget {
  const _NavItem({required this.section, required this.selected, required this.badge, required this.urgent, required this.onTap});

  final AppSection section;
  final bool selected;
  final int badge;
  final bool urgent;
  final VoidCallback onTap;

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final sel = widget.selected;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        // One label for screen readers (and the contrast check), with the
        // count as its value.
        child: Semantics(
          button: true,
          selected: sel,
          label: widget.section.label,
          value: widget.badge > 0 ? '${widget.badge}' : null,
          excludeSemantics: true,
          child: AnimatedContainer(
            duration: context.motion(Motion.fast),
            height: context.denseLayout ? 38 : 44,
            padding: const EdgeInsets.symmetric(horizontal: Space.md),
            decoration: BoxDecoration(
              color: sel ? nf.chromeRaised : (_hover ? nf.onChrome.withValues(alpha: 0.05) : Colors.transparent),
              borderRadius: Radii.rMd,
            ),
            child: Row(children: [
              AnimatedContainer(
                duration: context.motion(Motion.fast),
                width: 3,
                height: sel ? 18 : 0,
                margin: const EdgeInsets.only(right: Space.sm),
                decoration: BoxDecoration(color: nf.chromeSelected, borderRadius: Radii.rPill),
              ),
              Icon(sel ? widget.section.selectedIcon : widget.section.icon, size: 20, color: sel ? nf.chromeSelected : nf.onChromeMuted),
              const SizedBox(width: Space.md),
              Expanded(
                child: Text(
                  widget.section.label,
                  style: context.text.labelLarge?.copyWith(
                    color: sel ? nf.onChrome : nf.onChromeMuted,
                    fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              if (widget.badge > 0)
                Container(
                  constraints: const BoxConstraints(minWidth: 22),
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    // Opaque, so the count reads the same on the see-through
                    // chrome as on the others.
                    color: widget.urgent
                        ? nf.chromeUrgent
                        : Color.alphaBlend(nf.onChrome.withValues(alpha: sel ? 0.16 : 0.10), sel ? nf.chromeRaised : nf.chrome.withValues(alpha: 1)),
                    borderRadius: Radii.rPill,
                  ),
                  child: Text(
                    '${widget.badge}',
                    textAlign: TextAlign.center,
                    style: context.text.labelSmall?.copyWith(color: widget.urgent ? nf.onChromeUrgent : nf.onChrome, fontWeight: FontWeight.w700),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _ConnectedSummary extends StatelessWidget {
  const _ConnectedSummary({required this.accounts, required this.onTap});
  final List<ConnectedAccount> accounts;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final auto = accounts.where((a) => a.tier != PlatformTier.handoff).length;
    final hand = accounts.length - auto;
    return Material(
      color: nf.chromeRaised,
      borderRadius: Radii.rMd,
      child: InkWell(
        borderRadius: Radii.rMd,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(Space.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            PlatformStack(accounts.map((a) => a.platformId).toList(), size: 22, max: 7),
            const SizedBox(height: Space.sm),
            Text('${accounts.length} connected', style: context.text.labelMedium?.copyWith(color: nf.onChrome)),
            const SizedBox(height: 2),
            Text(
              '$auto automatic${hand > 0 ? ' · $hand hand-off' : ''}',
              style: context.text.bodySmall?.copyWith(color: nf.onChromeMuted, fontSize: 11.5),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail({required this.current, required this.badges, required this.onSelect, required this.onNewPost});

  final AppSection current;
  final Map<AppSection, int> badges;
  final ValueChanged<AppSection> onSelect;
  final VoidCallback onNewPost;

  static const double width = 88;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final dense = context.denseLayout;
    return Container(
      width: width,
      decoration: BoxDecoration(color: nf.chrome, border: _chromeEdge(nf)),
      padding: EdgeInsets.symmetric(vertical: dense ? Space.md : Space.xl),
      child: Column(children: [
        const NeforumMark(size: 38),
        SizedBox(height: dense ? Space.lg : Space.xxl),
        Tooltip(
          message: 'New post',
          child: GestureDetector(
            onTap: onNewPost,
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: Container(
                width: dense ? 46 : 52,
                height: dense ? 46 : 52,
                decoration: BoxDecoration(color: nf.chromeAccent, borderRadius: Radii.rLg, boxShadow: nf.glow(nf.chromeAccent, strength: 0.6)),
                child: Icon(Icons.add_rounded, color: nf.onChromeAccent, size: 26),
              ),
            ),
          ),
        ),
        SizedBox(height: dense ? Space.xs : Space.sm),
        const _HistoryButtons(size: 34),
        SizedBox(height: dense ? Space.xs : Space.sm),
        // A short window (or a big zoom) scrolls the sections instead of
        // cutting off the last one.
        Expanded(
          child: SingleChildScrollView(
            child: Column(children: [
              for (final s in AppSection.values)
                _RailItem(section: s, selected: s == current, badge: badges[s] ?? 0, urgent: s == AppSection.activity, onTap: () => onSelect(s)),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({required this.section, required this.selected, required this.badge, required this.urgent, required this.onTap});

  final AppSection section;
  final bool selected;
  final int badge;
  final bool urgent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final icon = Icon(selected ? section.selectedIcon : section.icon, size: 22, color: selected ? nf.onChromeAccent : nf.onChromeMuted);
    return Padding(
      padding: EdgeInsets.symmetric(vertical: context.denseLayout ? Space.xxs : Space.xs),
      // One label for screen readers (and the contrast check), with the count
      // as its value, as in the sidebar.
      child: Semantics(
        button: true,
        selected: selected,
        label: section.label,
        value: badge > 0 ? '$badge' : null,
        child: InkWell(
          onTap: onTap,
          borderRadius: Radii.rMd,
          child: ExcludeSemantics(
            child: SizedBox(
              width: 72,
              child: Column(children: [
                AnimatedContainer(
                  duration: context.motion(Motion.fast),
                  width: 52,
                  height: 32,
                  decoration: BoxDecoration(color: selected ? nf.chromeAccent : Colors.transparent, borderRadius: Radii.rPill),
                  child: Center(child: _ChromeBadge(count: badge, urgent: urgent, child: icon)),
                ),
                const SizedBox(height: Space.xs),
                Text(
                  section.label,
                  style: context.text.labelSmall?.copyWith(color: selected ? nf.onChrome : nf.onChromeMuted, fontWeight: selected ? FontWeight.w700 : FontWeight.w500),
                ),
                const SizedBox(height: Space.xs),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _DemoBanner extends StatelessWidget {
  const _DemoBanner();

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: Space.lg, vertical: Space.sm),
      decoration: BoxDecoration(color: nf.warningSoft, border: Border(bottom: BorderSide(color: nf.border))),
      child: Row(children: [
        Icon(Icons.science_rounded, size: 16, color: nf.warning),
        const SizedBox(width: Space.sm),
        Expanded(
          child: Text(
            Env.isWeb
                ? 'Web preview: a demo workspace. Nothing is posted for real. Install the app for Android, iOS, macOS, Windows or Linux to post.'
                : 'Demo workspace: sample accounts, nothing is posted for real.',
            style: context.text.bodySmall?.copyWith(color: nf.text),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (!Env.isWeb)
          TextButton(
            onPressed: () => NeforumRoot.of(context).setDemo(false),
            // The accent lacks contrast on the dark theme's amber tint.
            style: TextButton.styleFrom(foregroundColor: nf.text),
            child: const Text('Leave demo'),
          ),
      ]),
    );
  }
}

/// The system keyring cannot be used (Linux without a Secret Service, or a
/// locked keyring): says so over every screen until it works again, since
/// no account can connect or post meanwhile.
class _KeyringBanner extends StatelessWidget {
  const _KeyringBanner();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: SecureSecretStore.unavailableReason,
      builder: (context, reason, _) {
        if (reason == null) return const SizedBox.shrink();
        final nf = context.nf;
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: Space.lg, vertical: Space.sm),
          decoration: BoxDecoration(color: nf.dangerSoft, border: Border(bottom: BorderSide(color: nf.border))),
          child: Row(children: [
            Icon(Icons.key_off_rounded, size: 16, color: nf.danger),
            const SizedBox(width: Space.sm),
            Expanded(child: Text(reason, style: context.text.bodySmall?.copyWith(color: nf.text))),
            TextButton(onPressed: SecureSecretStore.verifyAvailable, child: const Text('Check again')),
          ]),
        );
      },
    );
  }
}

/// D9: notifications are off. Over every section until closed, and back when a
/// post finishes unseen or, on iOS, a post is scheduled that needs the
/// reminder. Settings and the pill on Activity stay either way.
class _NotificationsBanner extends ConsumerWidget {
  const _NotificationsBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(notificationAccessProvider);
    final closedAt = ref.watch(settingsProvider.select((s) => s.notificationBannerClosedAt));
    final atRisk = Env.isIOS ? ref.watch(scheduledPostsProvider).where((p) => p.needsDeviceAtSchedule).toList() : const <Post>[];
    final neededAt = atRisk.isEmpty ? null : atRisk.map((p) => p.updatedAt).reduce((a, b) => a.isAfter(b) ? a : b);
    if (!notificationBannerVisible(view, demo: ref.watch(isDemoProvider), closedAt: closedAt, reminderNeededAt: neededAt)) return const SizedBox.shrink();
    final words = notificationBannerText(view, remindersAtRisk: atRisk.isNotEmpty);
    final nf = context.nf;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.only(left: Space.lg, right: Space.xs, top: Space.xs, bottom: Space.xs),
      decoration: BoxDecoration(color: words.urgent ? nf.dangerSoft : nf.warningSoft, border: Border(bottom: BorderSide(color: nf.border))),
      child: Row(children: [
        Icon(Icons.notifications_off_outlined, size: 16, color: words.urgent ? nf.danger : nf.warning),
        const SizedBox(width: Space.sm),
        Expanded(child: Text(words.text, style: context.text.bodySmall?.copyWith(color: nf.text))),
        TextButton(
          onPressed: () => turnOnNotifications(context, ref),
          style: TextButton.styleFrom(foregroundColor: nf.text),
          child: Text(words.action),
        ),
        IconButton(
          tooltip: 'Hide this',
          onPressed: () => closeNotificationsBanner(ref),
          icon: const Icon(Icons.close_rounded, size: 18),
        ),
      ]),
    );
  }
}

/// UI implementation of [UiBridge] attached to the root navigator.
class _ShellUiBridge implements UiBridge {
  BuildContext? get _ctx => rootNavigatorKey.currentContext;

  @override
  bool get interactive => _ctx != null && canShowUi(canRaiseWindow: Env.isDesktop, lifecycle: WidgetsBinding.instance.lifecycleState);

  @override
  Future<String?> askPaste(Uri authorizationUrl, Uri redirectUri) async {
    final ctx = _ctx;
    if (ctx == null) return null;
    return showPasteCodeDialog(ctx, authorizationUrl: authorizationUrl, redirectUri: redirectUri);
  }

  @override
  Future<HandoffDecision> showHandoff(HandoffPlan plan, {required Post post, required ConnectedAccount account, required PostVariant variant}) async {
    final ctx = _ctx;
    if (ctx == null) return (choice: HandoffChoice.later, note: null);
    await DesktopIntegration.instance.showWindow();
    if (!ctx.mounted) return (choice: HandoffChoice.later, note: null);
    return showHandoffSheet(ctx, plan: plan, post: post, account: account, variant: variant);
  }
}
