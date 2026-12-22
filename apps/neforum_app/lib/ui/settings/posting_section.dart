
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:neforum_core/neforum_core.dart' hide Visibility;

import '../../brand/platform_brand.dart';
import '../../state/providers.dart';
import '../../state/publishing_order.dart';
import '../../state/settings.dart';
import '../../state/shrunk_videos.dart';
import '../../theme/tokens.dart';
import '../compose/publishing_order_sheet.dart';
import 'setting_row.dart';

/// 1.4.3: the Publishing order row of Settings > Posting, for tests.
const kPublishingOrderRowKey = ValueKey('settings-publishing-order');

class PostingSettingsSection extends ConsumerWidget {
  const PostingSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    final canShrink = ref.watch(videoShrinkingSupportedProvider).value ?? false;
    final registry = ref.watch(registryProvider);
    final ordered = ref.watch(publishingSequenceProvider).accounts;
    String nameOf(ConnectedAccount a) => registry.descriptor(a.platformId)?.name ?? a.platformId;
    final shown = ordered.take(4).toList();
    final now = ordered.isEmpty
        ? null
        : 'Now: ${[for (var i = 0; i < shown.length; i++) '${i + 1}. ${nameOf(shown[i])}'].join(', ')}'
            '${ordered.length > shown.length ? ', and ${ordered.length - shown.length} more' : ''}.';
    return SettingsSection(title: 'Posting', icon: Icons.send_outlined, subtitle: 'How NEFORUM adapts one post for many networks.', children: [
      // 1.4.3: publishing order
      SettingRow(
        key: kPublishingOrderRowKey,
        title: 'Publishing order',
        description: now == null ? kPublishingOrderDescription : '$kPublishingOrderDescription $now',
        stackOnCompact: true,
        trailing: OutlinedButton(
          onPressed: ordered.isEmpty ? null : () => showPublishingOrder(context),
          child: const Text('Change order'),
        ),
      ),
      SettingChoice<OverflowStrategy>(
        title: 'When a post is too long for a network',
        value: s.overflow,
        onChanged: (v) => n.update((x) => x.copyWith(overflow: v)),
        options: const [
          (OverflowStrategy.threadOrError, 'Split into a thread, or ask me to shorten it', 'Recommended. Networks without threads ask you to customize the text.'),
          (OverflowStrategy.threadOrTruncate, 'Split into a thread, or shorten it with …', 'Never blocks posting.'),
          (OverflowStrategy.truncate, 'Always shorten it with …', 'Never makes threads.'),
          (OverflowStrategy.error, 'Never change my text', 'You customize the text for networks where it does not fit.'),
        ],
      ),
      SettingChoice<PhotoFitMode>(
        title: 'When a photo does not fit a network',
        description: 'That network gets an adjusted copy. Your photo stays as it is everywhere else.',
        value: s.photoFit,
        onChanged: (v) => n.update((x) => x.copyWith(photoFit: v)),
        options: const [
          (PhotoFitMode.pad, 'Add borders', 'Recommended. The whole photo stays, on a soft blur of its colours.'),
          (PhotoFitMode.color, 'Fill with its colours', 'The whole photo stays, and its colours flow into the space around it.'),
          (PhotoFitMode.crop, 'Crop it to fit', 'Cuts the edges, keeping the middle.'),
          (PhotoFitMode.off, 'Never change my photos', 'The network shows an error and you replace the photo yourself.'),
        ],
      ),
      SettingRow(
        title: 'Fill the whole frame',
        description: 'Photos fill TikTok 9:16 and Instagram 4:5 (stories 9:16), the way chosen above.',
        enabled: s.photoFit != PhotoFitMode.off,
        below: Wrap(spacing: Space.sm, runSpacing: Space.sm, children: [
          for (final id in const ['tiktok', 'instagram'])
            FilterChip(
              label: Text(ref.watch(registryProvider).descriptor(id)?.name ?? id),
              avatar: PlatformTile(id, size: 18),
              selected: s.fillsFrame(id),
              onSelected: s.photoFit == PhotoFitMode.off
                  ? null
                  : (on) => n.update((x) => x.copyWith(
                        fillFramePlatforms: on ? {...x.fillFramePlatforms, id}.toList() : x.fillFramePlatforms.where((p) => p != id).toList(),
                      )),
            ),
        ]),
      ),
      SettingRow(
        title: 'Write the caption on the first photo or video',
        description: 'On the photo or in a block above it (Settings > Text cards sets the style). A video gets the block above it. The caption is still posted as text too.',
        below: Wrap(spacing: Space.sm, runSpacing: Space.sm, children: [
          for (final id in const ['tiktok', 'instagram'])
            FilterChip(
              label: Text(ref.watch(registryProvider).descriptor(id)?.name ?? id),
              avatar: PlatformTile(id, size: 18),
              selected: s.captionOnPhoto(id),
              onSelected: (on) => n.update((x) => x.copyWith(
                    captionPhotoPlatforms: on ? {...x.captionPhotoPlatforms, id}.toList() : x.captionPhotoPlatforms.where((p) => p != id).toList(),
                  )),
            ),
        ]),
      ),
      // 1.4.1: Instagram stories
      SettingSwitch(
        title: 'Write the caption on the Instagram story too',
        description: 'For Post + Story, when the caption goes on Instagram\'s photo.',
        value: s.captionOnStory,
        onChanged: (v) => n.update((x) => x.copyWith(captionOnStory: v)),
      ),
      // 1.3: video
      SettingSwitch(
        title: 'Shrink videos that are too big for a network',
        description: canShrink
            ? 'A network whose size limit the video is over gets a smaller copy, made on this device. Long videos take a while.'
            : 'This device cannot make smaller copies. Shrink a video that is too big before you attach it.',
        value: s.shrinkOversizedVideos,
        onChanged: canShrink ? (v) => n.update((x) => x.copyWith(shrinkOversizedVideos: v)) : null,
      ),
      SettingSwitch(title: 'Number thread parts', description: 'Adds (1/3), (2/3)… to each part.', value: s.threadNumbering, onChanged: (v) => n.update((x) => x.copyWith(threadNumbering: v))),
      // 1.4.3: thread media
      SettingChoice<ThreadMediaLayout>(
        key: const Key('thread-media-layout'),
        title: 'Media in a thread',
        description: 'X, Bluesky, Mastodon and Misskey post media with each part. Other networks get all of it on the first post.',
        value: s.threadMediaLayout,
        onChanged: (v) => n.update((x) => x.copyWith(threadMediaLayout: v)),
        options: const [
          (ThreadMediaLayout.perPart, 'Media for each part', 'Every part has its own Add media.'),
          (ThreadMediaLayout.singleTray, 'One media tray for the post', 'Everything goes under the first part. The Part chip on an item moves it.'),
        ],
      ),
      SettingSwitch(title: 'Add my hashtags to the text', description: 'Where the network has no separate tags field.', value: s.appendHashtags, onChanged: (v) => n.update((x) => x.copyWith(appendHashtags: v))),
      SettingSwitch(title: 'Add my link to the text', description: 'Where the network has no link field.', value: s.appendLink, onChanged: (v) => n.update((x) => x.copyWith(appendLink: v))),
      SettingSwitch(
        title: 'Mention @everyone on Discord',
        description: 'Notifies everyone in the channel. You can switch it for one post in Customize.',
        value: s.discordMentionEveryone,
        onChanged: (v) => n.update((x) => x.copyWith(discordMentionEveryone: v)),
      ),
      SettingSwitch(
        title: 'Hand off when an API limit is reached',
        description: 'NEFORUM opens the network\'s app for you instead of failing.',
        value: s.fallbackToHandoff,
        onChanged: (v) => n.update((x) => x.copyWith(fallbackToHandoff: v)),
      ),
      SettingSwitch(title: 'Ask before posting', value: s.confirmBeforePosting, onChanged: (v) => n.update((x) => x.copyWith(confirmBeforePosting: v))),
      SettingRow(
        title: 'Default visibility',
        description: 'For networks that support it.',
        trailing: DropdownButton<PostVisibility>(
          value: s.defaultVisibility,
          underline: const SizedBox.shrink(),
          borderRadius: Radii.rMd,
          items: const [
            DropdownMenuItem(value: PostVisibility.public, child: Text('Public')),
            DropdownMenuItem(value: PostVisibility.unlisted, child: Text('Unlisted')),
            DropdownMenuItem(value: PostVisibility.followers, child: Text('Followers only')),
            DropdownMenuItem(value: PostVisibility.private, child: Text('Private')),
          ],
          onChanged: (v) {
            if (v != null) n.update((x) => x.copyWith(defaultVisibility: v));
          },
        ),
      ),
    ]);
  }
}
