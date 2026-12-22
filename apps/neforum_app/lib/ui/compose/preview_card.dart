import 'dart:convert' show jsonEncode;
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:neforum_core/neforum_core.dart' hide Visibility;

import '../../brand/platform_brand.dart';
import '../../media/aligned_text.dart';
import '../../media/caption_fonts.dart' show CaptionFont, captionFontReadyProvider, prepareCaptionFont;
import '../../media/caption_overlay.dart';
import '../../media/caption_style.dart';
import '../../media/card_design.dart';
import '../../media/card_design_edits.dart';
import '../../media/card_renderer.dart' show CardDesignPainter, cardCoverDrawn;
import '../../media/card_templates.dart' show cardTemplateLabel;
import '../../media/text_card.dart';
import '../../media/text_card_background.dart';
import '../../platform/file_export.dart';
import '../../state/captioned_photos.dart';
import '../../state/composer.dart';
import '../../state/fitted_photos.dart';
import '../../state/providers.dart';
import '../../state/settings.dart' show TextCardAlignment;
import '../../state/story_placements.dart' show withoutPlacement;
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../theme/zoom.dart';
import '../../widgets/account_avatar.dart';
import '../../widgets/badges.dart';
import '../../widgets/buttons.dart';
import '../../widgets/char_ring.dart';
import '../../widgets/layout.dart';
import '../../widgets/media_thumb.dart';
import '../../widgets/selection_marks.dart';
import '../../widgets/surfaces.dart';
import 'caption_editor_sheet.dart';
import 'article_preview.dart';
import 'card_background_sheet.dart';
import 'card_design_view.dart';
import 'card_designer_sheet.dart';
import 'font_picker_sheet.dart';
import 'placement_switch.dart';
import 'rich_text.dart';
import 'text_card_style_editor.dart';

/// How a platform presents a post; drives the preview layout.
enum PreviewFamily { microblog, visual, forum, chat, blog }

/// "10 photos", "1 video", "3 photos and 1 video".
String mediaCountLabel(List<MediaAttachment> media) {
  final videos = media.where((m) => m.isVideo).length;
  final photos = media.where((m) => m.kind == MediaKind.image).length;
  String n(int count, String one) => '$count ${count == 1 ? one : '${one}s'}';
  return [if (photos > 0) n(photos, 'photo'), if (videos > 0) n(videos, 'video')].join(' and ');
}

/// The further posts of a series ([PostVariant.seriesPosts]) under a
/// network's preview: each with its number and its photos and videos, so
/// the split is seen before anything goes out.
class _SeriesPreview extends StatelessWidget {
  const _SeriesPreview({super.key, required this.variant, required this.platform});
  final PostVariant variant;
  final PlatformDescriptor platform;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final more = variant.seriesPosts.length;
    final total = more + 1;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(Icons.collections_outlined, size: 16, color: nf.textMuted),
        const SizedBox(width: Space.xs + 2),
        Expanded(
          child: Text('Then $more more ${more == 1 ? 'post' : 'posts'} on ${platform.name}, one after the other',
              style: context.text.labelMedium),
        ),
      ]),
      for (var i = 0; i < more; i++) ...[
        const SizedBox(height: Space.sm + 2),
        Text('Post ${i + 2} of $total · ${mediaCountLabel(variant.seriesPosts[i].media)}',
            style: context.text.bodySmall?.copyWith(color: nf.textFaint)),
        const SizedBox(height: Space.xs),
        MediaGrid(media: variant.seriesPosts[i].media),
      ],
    ]);
  }
}

PreviewFamily previewFamilyFor(String platformId, {bool artPlatform = false}) => switch (platformId) {
      _ when artPlatform => PreviewFamily.visual,
      'instagram' || 'tiktok' || 'pinterest' || 'youtube' || 'snapchat' || 'rumble' || 'odysee' || 'bitchute' => PreviewFamily.visual,
      'reddit' || 'lemmy' => PreviewFamily.forum,
      'telegram' || 'discord' || 'matrix' || 'whatsapp' => PreviewFamily.chat,
      'wordpress' || 'ghost' || 'emdash' || 'writefreely' || 'micropub' || 'devto' || 'hashnode' || 'substack' => PreviewFamily.blog,
      _ => PreviewFamily.microblog,
    };

/// Width / height of the media frame on photo-first platforms.
double _visualAspect(String platformId, List<MediaAttachment> media, {bool artPlatform = false}) {
  // Art sites show the work at its own shape.
  if (artPlatform) return (media.firstOrNull?.aspectRatio ?? 1).clamp(0.5, 2.0).toDouble();
  final video = media.isNotEmpty && media.first.isVideo;
  return switch (platformId) {
    // Instagram shows a feed photo at its own shape within 4:5 to 1.91:1.
    'instagram' => video ? 9 / 16 : (media.isEmpty ? 4 / 5 : (media.first.aspectRatio ?? 4 / 5).clamp(4 / 5, 1.91)),
    'tiktok' || 'snapchat' => 9 / 16,
    'pinterest' => 2 / 3,
    'youtube' || 'rumble' || 'odysee' || 'bitchute' => (media.isNotEmpty && (media.first.aspectRatio ?? 1.7) < 1) ? 9 / 16 : 16 / 9,
    _ => 1,
  };
}

/// One network's preview in the composer.
class PreviewCard extends ConsumerWidget {
  const PreviewCard({super.key, required this.preview, required this.onCustomize});

  final TargetPreview preview;
  final VoidCallback onCustomize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nf = context.nf;
    final p = preview;
    final d = p.descriptor;
    final v = p.variant;
    // A network's own time is set in the schedule, and Post / Story on the
    // preview itself (1.4.3), not by customizing.
    final customized = !withoutPlacement(p.target.overrides).copyWith(clearScheduledAt: true).isEmpty;
    final stories = ref.watch(registryProvider).byId(p.account.platformId)?.supportsStories(p.account) ?? false;
    final hasErrors = p.issues.hasErrors;
    final family = previewFamilyFor(d.id, artPlatform: d.isArtPlatform);
    final rules = d.text;
    final used = rules.maxLength == null ? v.text.characters.length : TextCounter.count(v.text, rules);
    // 1.4.4: articles. The article's own report is shown in full by its section.
    final articleMode = ref.watch(composerProvider.select((c) => c.isArticle));
    final shownIssues = v.hasArticle ? [for (final i in p.issues) if (i.field != 'article') i] : p.issues;

    final body = _previewBody(p, family, saved: false);

    return NfCard(
      padding: EdgeInsets.zero,
      borderColor: hasErrors ? nf.danger.withValues(alpha: 0.7) : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.md, Space.md, Space.sm, Space.md),
          child: Row(children: [
            PlatformTile(d.id, size: 28),
            const SizedBox(width: Space.sm + 2),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  Flexible(child: Text(d.name, overflow: TextOverflow.ellipsis, style: context.text.titleSmall)),
                  const SizedBox(width: Space.sm),
                  TierBadge(p.account.tier),
                  if (customized) ...[
                    const SizedBox(width: Space.xs),
                    const StatusPill('Customized', tone: Tone.accent, dense: true),
                  ],
                ]),
                Text(p.account.handle ?? p.account.displayName, overflow: TextOverflow.ellipsis, style: context.text.bodySmall?.copyWith(color: nf.textFaint, fontSize: 11.5)),
              ]),
            ),
            CharRing(used: used, max: rules.maxLength, parts: v.isThread ? v.threadParts.length : 1, size: 20, alwaysShowCount: true),
            const SizedBox(width: Space.xs),
            ToolButton(icon: Icons.tune_rounded, tooltip: 'Customize for ${d.name}', onPressed: onCustomize, size: 34, active: customized),
          ]),
        ),
        // 1.4.3: Post / Story / Post + Story in plain sight, remembered for
        // the account's next posts.
        if (stories)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.md, 0, Space.md, Space.md),
            child: PlacementSwitch(
              accountId: p.account.id,
              network: d.name,
              value: placementOfExtra(p.target.overrides.extra),
              onChanged: (v) => ref.read(composerProvider.notifier).setPlacement(p.account.id, v),
            ),
          ),
        Divider(height: 1, color: nf.border),
        Padding(padding: const EdgeInsets.all(Space.md + 2), child: body),
        // 1.4.4: articles. What this network gets of the article, before
        // posting; or, while the post is an article, what it gets instead.
        if (v.hasArticle) ...[
          Divider(height: 1, color: nf.border),
          ArticlePreviewSection(key: ValueKey('article-section-${p.account.id}'), preview: p),
        ] else if (articleShortVersionNote(p, articleMode: articleMode) case final note?)
          Padding(
            key: ValueKey('article-short-note-${p.account.id}'),
            padding: const EdgeInsets.fromLTRB(Space.md + 2, 0, Space.md + 2, Space.md),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.short_text_rounded, size: 15, color: nf.textFaint),
              const SizedBox(width: Space.sm),
              Expanded(child: Text(note, style: context.text.bodySmall?.copyWith(color: nf.textMuted, fontSize: 12))),
            ]),
          ),
        // 1.3.4: what does not fit in one post goes on in further posts.
        if (v.seriesPosts.isNotEmpty) ...[
          Divider(height: 1, color: nf.border),
          Padding(padding: const EdgeInsets.all(Space.md + 2), child: _SeriesPreview(key: ValueKey('series-preview-${d.id}'), variant: v, platform: d)),
        ],
        if (shownIssues.isNotEmpty) ...[
          Divider(height: 1, color: nf.border),
          _Issues(issues: shownIssues),
        ],
        if (customized)
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(right: Space.sm, bottom: Space.xs),
              child: TextButton.icon(
                onPressed: () => ref.read(composerProvider.notifier).clearOverride(p.account.id),
                icon: const Icon(Icons.restart_alt_rounded, size: 16),
                label: const Text('Use the main post'),
                style: TextButton.styleFrom(foregroundColor: nf.textMuted, textStyle: context.text.labelMedium),
              ),
            ),
          ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Families
// ---------------------------------------------------------------------------

/// Saved variants already contain their output files. Never rebuild a
/// caption or a text card from the draft currently open in Compose.
class SavedPreviewCard extends StatelessWidget {
  const SavedPreviewCard({super.key, required this.preview});
  final TargetPreview preview;

  @override
  Widget build(BuildContext context) {
    final d = preview.descriptor;
    final family = previewFamilyFor(d.id, artPlatform: d.isArtPlatform);
    return NfCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          PlatformTile(d.id, size: 28),
          const SizedBox(width: Space.sm),
          Expanded(child: Text('${d.name} / ${preview.account.handle ?? preview.account.displayName}', style: context.text.titleSmall)),
        ]),
        const Divider(height: Space.xxl),
        _previewBody(preview, family, saved: true),
        if (preview.variant.seriesPosts.isNotEmpty)
          _SeriesPreview(variant: preview.variant, platform: d),
      ]),
    );
  }
}

Widget _previewBody(TargetPreview p, PreviewFamily family, {required bool saved}) => switch (family) {
      PreviewFamily.microblog => _Microblog(p: p, saved: saved),
      PreviewFamily.visual when saved => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (p.variant.media.length == 1)
            LayoutBuilder(builder: (context, constraints) {
              final aspect = _visualAspect(p.descriptor.id, p.variant.media, artPlatform: p.descriptor.isArtPlatform);
              return MediaThumb(p.variant.media.first, size: constraints.maxWidth / aspect, aspect: aspect, fit: BoxFit.contain);
            })
          else if (p.variant.media.isNotEmpty)
            MediaGrid(media: p.variant.media),
          if (p.variant.title case final title?) Text(title),
          _PostText(p.variant.text, empty: p.variant.media.isEmpty),
        ]),
      PreviewFamily.visual => _Visual(p: p),
      PreviewFamily.forum => _Forum(p: p, saved: saved),
      PreviewFamily.chat => _Chat(p: p, saved: saved),
      PreviewFamily.blog => _Blog(p: p, saved: saved),
    };

class _Microblog extends StatelessWidget {
  const _Microblog({required this.p, required this.saved});
  final bool saved;
  final TargetPreview p;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final v = p.variant;
    final parts = v.isThread ? v.threadParts : [v.text];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < parts.length; i++)
        // Thread connector painted behind the row (MediaGrid uses
        // LayoutBuilder, which cannot run inside IntrinsicHeight).
        Stack(children: [
          if (i < parts.length - 1)
            Positioned(left: 17, top: 40, bottom: 4, child: Container(width: 2, color: nf.hairline)),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AccountAvatar(p.account, size: 36, showBadge: false),
            const SizedBox(width: Space.md),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: i < parts.length - 1 ? Space.lg : 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Flexible(child: Text(p.account.displayName, overflow: TextOverflow.ellipsis, style: context.text.labelLarge)),
                    const SizedBox(width: Space.xs + 2),
                    if (!saved) Text('· now', style: context.text.bodySmall?.copyWith(color: nf.textFaint)),
                    if (parts.length > 1) ...[
                      const Spacer(),
                      Text('${i + 1}/${parts.length}', style: monoStyle(context, size: 11, color: nf.textFaint)),
                    ],
                  ]),
                  if (i == 0 && v.contentWarning != null) _CwBar(text: v.contentWarning!),
                  const SizedBox(height: 3),
                  _PostText(parts[i], empty: v.media.isEmpty),
                  // A poll or quiz post shows no images (an image poll shows them as its answers).
                  if (i == 0 && v.poll != null) ...[
                    const SizedBox(height: Space.sm + 2),
                    PollPreview(poll: v.poll!, media: v.media),
                  ] else if (saved ? null : _textCardOf(v.mediaOfPart(i)) case final card?) ...[
                    // 1.3.1: the card on every network, drawn as it is saved.
                    const SizedBox(height: Space.sm + 2),
                    _TextCardPreview(p: p, placeholder: card),
                  ] else if (v.mediaOfPart(i).isNotEmpty) ...[
                    const SizedBox(height: Space.sm + 2),
                    MediaGrid(media: v.mediaOfPart(i)),
                  ],
                  if (i == 0 && v.mediaOfPart(0).isEmpty && v.link != null) ...[
                    const SizedBox(height: Space.sm + 2),
                    _LinkCard(url: v.link!),
                  ],
                ]),
              ),
            ),
          ]),
        ]),
    ]);
  }
}

class _Visual extends ConsumerWidget {
  const _Visual({required this.p});
  final TargetPreview p;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nf = context.nf;
    final v = p.variant;
    final id = p.descriptor.id;
    final placeholder = _textCardOf(v.media);
    final card = placeholder == null ? null : textCardThemeOf(placeholder);
    // A story's card is full screen (9:16): the placeholder carries its size.
    final cardSize = placeholder == null ? textCardSize(id) : textCardSizeOf(placeholder, id);
    final settings = ref.watch(settingsProvider);
    final composer = ref.watch(composerProvider);
    final first = v.media.firstOrNull;
    final isPhoto = card == null && first != null && first.kind == MediaKind.image;
    // A photo NEFORUM fits: the composer checks a stand-in with the fitted
    // shape; show the photo the user attached, the way it will be fitted.
    final original = isPhoto && first.derivedFrom != null ? composer.media.where((m) => m.id == first.derivedFrom).firstOrNull : null;
    final captionOn = isPhoto && captionOnPhotoFor(id, settings, composer.captionOnPhoto);
    final captionStyle = captionStyleFor(composer.captionStyle, settings);
    if (captionOn) ref.watch(captionFontReadyProvider(captionStyle.customFont)); // 1.3: loads the caption's own font
    // A video on Instagram or TikTok can get the caption in a block above it
    // where this device can compose videos.
    final isVideo = card == null && first != null && first.isVideo;
    final videoCaptions = isVideo && kCaptionPhotoPlatforms.contains(id) && (ref.watch(videoCaptionsSupportedProvider).value ?? false);
    final videoCaptionOn = videoCaptions &&
        captionOnPhotoFor(id, settings, composer.captionOnPhoto) &&
        captionStyle.placement == CaptionPlacement.blockAbove;
    // The caption in a block above the photo or video: the preview is the
    // network's whole frame, as it will be saved.
    final blockFrame = videoCaptionOn
        ? videoFrameAspect(id)
        : (captionOn && captionStyle.placement == CaptionPlacement.blockAbove ? fullFrameAspect(id, v) : null);
    final aspect = card != null
        ? cardSize.width / cardSize.height
        : blockFrame ??
            ((original != null && first!.aspectRatio != null)
                ? first.aspectRatio!
                : _visualAspect(id, v.media, artPlatform: p.descriptor.isArtPlatform));
    return LayoutBuilder(builder: (context, c) {
      final maxW = aspect < 1 ? (c.maxWidth * 0.62).clamp(160.0, 300.0) : c.maxWidth;
      final w = maxW.toDouble();
      final h = w / aspect;
      final frame = placeholder != null
          ? _TextCardPreview(p: p, placeholder: placeholder)
          : v.media.isEmpty
          ? Container(
              width: w,
              height: h,
              decoration: BoxDecoration(color: nf.surfaceSunken, borderRadius: Radii.rMd, border: Border.all(color: nf.border)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.add_photo_alternate_outlined, color: nf.textFaint, size: 30),
                const SizedBox(height: Space.sm),
                Text(
                  // 1.4.1: what the network takes, said as it is.
                  p.descriptor.media.requiresMedia
                      ? p.descriptor.media.maxImages == 0
                          ? '${p.descriptor.name} uploads a video: add one'
                          : p.descriptor.media.maxVideos == 0
                              ? '${p.descriptor.name} needs a photo'
                              : '${p.descriptor.name} needs a photo or video'
                      : 'Add a photo or video',
                  textAlign: TextAlign.center,
                  style: context.text.bodySmall?.copyWith(color: nf.textFaint),
                ),
              ]),
            )
          : Stack(children: [
              if (isVideo && blockFrame != null)
                SizedBox(
                  width: w,
                  height: h,
                  child: ClipRRect(
                    borderRadius: Radii.rMd,
                    child: Stack(fit: StackFit.expand, children: [
                      CaptionBlockFrame(
                        platformId: id,
                        photo: null,
                        text: captionStyle.wordsFor(captionWords(_previewPost(ref), p.target)),
                        style: captionStyle,
                        fit: settings.photoFit,
                        frameAspect: blockFrame,
                        // Where the video plays, as the saved video has it.
                        contentAspect: first.aspectRatio,
                      ),
                    ]),
                  ),
                )
              else if (isPhoto && blockFrame != null)
                SizedBox(
                  width: w,
                  height: h,
                  child: ClipRRect(
                    borderRadius: Radii.rMd,
                    child: CaptionBlockFrame(
                      platformId: id,
                      photo: original ?? composer.media.where((m) => m.id == first.id).firstOrNull ?? first,
                      text: captionStyle.wordsFor(captionWords(_previewPost(ref), p.target)),
                      style: captionStyle,
                      fit: settings.photoFit,
                      frameAspect: blockFrame,
                    ),
                  ),
                )
              else if (isPhoto)
                SizedBox(
                  width: w,
                  height: h,
                  child: ClipRRect(
                    borderRadius: Radii.rMd,
                    child: Stack(fit: StackFit.expand, children: [
                      _PreviewPhoto(
                        photo: first,
                        original: original,
                        mode: settings.photoFit,
                        frameAspect: aspect,
                        // TikTok shows a photo that is not 9:16 whole, on black.
                        letterbox: id == 'tiktok',
                      ),
                      if (captionOn)
                        CustomPaint(
                          painter: CaptionOverlayPainter(
                            text: captionStyle.wordsFor(captionWords(_previewPost(ref), p.target)),
                            font: captionStyle.font.resolve(id),
                            style: captionStyle,
                            safe: captionSafeArea(id, aspect),
                          ),
                        ),
                    ]),
                  ),
                )
              else
                MediaThumb(v.media.first, size: h, aspect: aspect, radius: Radii.rMd),
              if (v.media.length > 1)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.6), borderRadius: Radii.rPill),
                    child: Text('1/${v.media.length}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                  ),
                ),
            ]);
      // A single photo on a network that takes text cards can carry the words
      // as a card over it instead.
      final cardOnPhoto = isPhoto &&
          settings.textCards &&
          takesTextCards(p.descriptor) &&
          v.media.length == 1 &&
          first.mimeType != 'image/gif' &&
          v.text.trim().isNotEmpty;
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Center(child: frame),
        if (isPhoto && (kCaptionPhotoPlatforms.contains(id) || fullFrameAspect(id, v) != null || cardOnPhoto)) ...[
          const SizedBox(height: Space.sm),
          Center(
            child: _PhotoOptions(
              platform: p.descriptor,
              variant: v,
              captionOn: captionOn,
              cardPhoto: cardOnPhoto ? (original ?? composer.media.where((m) => m.id == first.id).firstOrNull) : null,
            ),
          ),
        ],
        if (videoCaptions) ...[
          const SizedBox(height: Space.sm),
          Center(child: _VideoCaptionOption(platform: p.descriptor, captionOn: videoCaptionOn)),
        ],
        const SizedBox(height: Space.sm + 2),
        if ((v.title ?? '').isNotEmpty) ...[
          Text(v.title!, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.titleSmall),
          const SizedBox(height: 2),
        ],
        RichText(
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
          text: TextSpan(
            style: context.text.bodyMedium,
            children: [
              TextSpan(text: '${p.account.handle?.replaceFirst('@', '') ?? p.account.displayName}  ', style: context.text.labelLarge),
              ...highlightSpans(v.text, context.text.bodyMedium!, nf),
            ],
          ),
        ),
      ]);
    });
  }
}

/// The composer's current post, for the words on a text card.
Post _previewPost(WidgetRef ref) => ref.read(composerProvider).toPost(id: 'preview', status: PostStatus.draft, now: DateTime.now());

/// The stand-in for a text card when it leads [media] (a card is always the
/// only item where it goes); null otherwise.
MediaAttachment? _textCardOf(List<MediaAttachment> media) => media.isNotEmpty && isTextCardPlaceholder(media.first) ? media.first : null;

/// A network's text card in its preview: at the size the card is saved at
/// for that network (its [placeholder] carries it), drawn by the painter that
/// draws the saved card, with the card's style controls under it. Every
/// preview family shows it the same way, so the card on every network
/// (1.3) is seen and edited in each network's preview, not only in
/// Instagram's.
class _TextCardPreview extends ConsumerWidget {
  const _TextCardPreview({required this.p, required this.placeholder});
  final TargetPreview p;
  final MediaAttachment placeholder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nf = context.nf;
    final id = p.descriptor.id;
    final composer = ref.watch(composerProvider);
    final theme = textCardThemeOf(placeholder) ?? TextCardTheme.dark;
    final branded = textCardBrandedOf(placeholder);
    final font = textCardFontOf(placeholder);
    final customFont = textCardCustomFontOf(placeholder);
    final alignment = textCardAlignmentOf(placeholder);
    final showsHandle = textCardShowsHandleOf(placeholder);
    final text = textCardText(_previewPost(ref), p.target);
    // 1.3.5: cards. The style, and the @handle the card shows: the style's
    // own, else this account's.
    final style = textCardStyleOf(placeholder);
    final byline = style.bylineFor(p.account.handle ?? p.account.displayName);
    final size = textCardSizeOf(placeholder, id);
    final aspect = size.width / size.height;
    final background = textCardParametersOf(placeholder)?['background'] != null ? TextCardBackground.tryParse(composer.textCardBackground) : null;
    final safe = textCardSafeOf(placeholder) ? fullScreenSafeArea(id) : EdgeInsets.zero;
    // 1.3.1: cards. A card from the card designer is drawn by the renderer
    // of the saved card, at this network's size.
    final design = textCardDesignOf(placeholder);
    // 1.3.5 round 6: a design that places the words or the @handle can leave
    // some of them off this card (cut, or no room); say so under the card,
    // whether or not an editor is open.
    final fit = design != null && (design.placeWords || design.placeHandle) ? _wordsFitOf(_previewPost(ref), [(p, placeholder)], composer.textCardStyle, design) : null;
    final warning = fit == null ? null : textCardFitWarning(fit);
    // 1.4.3: cards. A shape this network does not show whole: the card
    // sits inside the network's own frame, and the preview says so.
    final frameNote = design == null ? textCardFrameNote(p.descriptor.name, style.shape, size) : null;
    return LayoutBuilder(builder: (context, c) {
      // Portrait cards at phone width; square and wider ones fill the column
      // up to a comfortable size.
      final w = aspect < 1 ? (c.maxWidth * 0.62).clamp(160.0, 300.0).toDouble() : c.maxWidth.clamp(0.0, 420.0).toDouble();
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Center(
          child: SizedBox(
            key: ValueKey('text-card-preview-$id'),
            width: w,
            child: ClipRRect(
              borderRadius: Radii.rMd,
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(borderRadius: Radii.rMd, border: Border.all(color: nf.hairline)),
                child: design != null
                    ? CardDesignView(
                        request: CardPreviewRequest.text(
                          design: design,
                          platformId: id,
                          size: size,
                          safe: safe,
                          text: text,
                          byline: showsHandle ? byline : null,
                          signed: branded,
                          background: background,
                        ),
                      )
                    : TextCardView(
                        text: text,
                        theme: theme,
                        font: font.resolve(id),
                        aspect: aspect,
                        byline: showsHandle ? byline : null,
                        branded: branded,
                        safe: safe,
                        alignment: alignment,
                        backdrop: previewBackdrop(ref, background),
                        customFont: customFont,
                        style: style,
                      ),
              ),
            ),
          ),
        ),
        if (warning != null)
          Padding(
            padding: const EdgeInsets.only(top: Space.sm),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.warning_amber_rounded, size: 16, color: nf.warning),
              const SizedBox(width: Space.xs),
              Flexible(child: Text(warning, key: ValueKey('text-card-fit-warning-$id'), style: context.text.bodySmall)),
            ]),
          ),
        if (frameNote != null)
          Padding(
            padding: const EdgeInsets.only(top: Space.sm),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.crop_free_rounded, size: 16, color: nf.textMuted),
              const SizedBox(width: Space.xs),
              Flexible(
                child: Text(frameNote, key: ValueKey('text-card-frame-note-$id'), style: context.text.bodySmall?.copyWith(color: nf.textMuted)),
              ),
            ]),
          ),
        const SizedBox(height: Space.sm),
        Center(
          child: _CardStylePicker(
            key: ValueKey('text-card-style-$id'),
            current: theme,
            font: font,
            customFont: customFont,
            platform: p.descriptor,
            branded: branded,
            text: text,
            byline: byline,
            alignment: alignment,
            showsHandle: showsHandle,
            background: background,
            withText: composer.textCardWithText[id] ?? true,
            design: design,
            style: style,
            // 1.3.5: cards. "Text & @handle…" only where no master editor is:
            // with two or more cards the master editor above the previews
            // is the one place that edits every network's card.
            accountId: TextCardMasterPanel._cardsByNetwork(TextCardMasterPanel.withCards(ref.watch(composerPreviewsProvider))).length < 2 ? p.account.id : null,
          ),
        ),
      ]);
    });
  }
}

/// 1.3.5: cards. Opens the text card's "Text & @handle" editor for the
/// network of [accountId]'s preview: that network's card, live at its own
/// shape, above the [TextCardStyleEditor]. The style is the post's, so the
/// change reaches every network's card; the sheet says so when more than one
/// network gets one.
Future<void> _showTextCardStyleSheet(BuildContext context, {required String accountId}) {
  final sheet = _TextCardStyleSheet(accountId: accountId);
  if (context.isCompact) {
    return showModalBottomSheet<void>(context: context, isScrollControlled: true, useSafeArea: true, builder: (_) => sheet);
  }
  return showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 680, maxHeight: 860), child: sheet),
    ),
  );
}

class _TextCardStyleSheet extends ConsumerWidget {
  const _TextCardStyleSheet({required this.accountId});
  final String accountId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nf = context.nf;
    final previews = ref.watch(composerPreviewsProvider);
    final p = previews.where((x) => x.account.id == accountId).firstOrNull;
    final card = p == null ? null : _textCardOf(p.variant.mediaOfPart(0));
    // The post changed under the sheet (the card went away): nothing to edit.
    if (p == null || card == null) {
      return Padding(
        padding: const EdgeInsets.all(Space.xl),
        child: Text('This network no longer gets a text card.', style: context.text.bodyMedium),
      );
    }
    final others = TextCardMasterPanel._cardsByNetwork(TextCardMasterPanel.withCards(previews)).length - 1;
    final composer = ref.watch(composerProvider);
    final background = textCardParametersOf(card)?['background'] != null ? TextCardBackground.tryParse(composer.textCardBackground) : null;
    final picture = _TextCardPicture(p: p, placeholder: card, maxWidth: 260);
    final editor = TextCardStyleEditor(
      keyPrefix: 'text-card-style',
      ownHandles: [p.account.handle ?? p.account.displayName],
      // The style is the post's: with other cards, it speaks of all of them.
      where: others > 0 ? 'every network' : p.descriptor.name,
      master: others > 0,
      theme: textCardThemeOf(card) ?? TextCardTheme.dark,
      handleShownNowhere: !textCardShowsHandleOf(card),
      background: background,
      design: textCardDesignOf(card),
      // The sheet is opened for these controls: unfolded.
      initiallyExpanded: true,
      wordsFit: () => _wordsFitOf(_previewPost(ref), [(p, card)], composer.textCardStyle, textCardDesignOf(card)),
    );
    final wide = MediaQuery.sizeOf(context).width >= 760;
    return Material(
      color: Colors.transparent,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.xl, Space.lg, Space.sm, 0),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text('Text & @handle', style: context.text.titleMedium),
                Text(
                  others > 0 ? 'For the card on every network (${others + 1}), each at its own shape' : 'For the ${p.descriptor.name} card',
                  style: context.text.bodySmall?.copyWith(color: nf.textFaint),
                ),
              ]),
            ),
            IconButton(tooltip: 'Close', icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.of(context).maybePop()),
          ]),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(Space.xl, Space.sm, Space.xl, Space.xl),
            child: wide
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(width: 240, child: picture),
                    const SizedBox(width: Space.xl),
                    Expanded(child: editor),
                  ])
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Center(child: picture), editor]),
          ),
        ),
      ]),
    );
  }
}

/// 1.3.5: cards. How large [post]'s words come out on the networks' cards
/// ([cards]: each preview and its card's stand-in), against what the
/// editor's size control asks: on the classic card the size drawn against
/// the size at 100% ([TextCardPainter.measureWords]), on [design] the pixels
/// its words shrink to ([CardDesignPainter.drawnWordsSize]) against its
/// words' size. The network where they fall shortest; null without words.
///
/// Measured once per set of inputs (the words, each card's shape and
/// choices, the style or design) and kept for the last few: a composer
/// change that leaves them alone (a title, a schedule, another network's
/// setting) measures nothing again.
TextCardWordsFit? _wordsFitOf(Post post, List<(TargetPreview, MediaAttachment)> cards, TextCardStyle style, CardDesign? design) {
  final key = [
    design == null ? jsonEncode(style.toJson()) : jsonEncode(design.toJson()),
    for (final (p, m) in cards) '${p.account.id}|${p.account.handle}|${jsonEncode(m.renderParameters)}|${m.width}x${m.height}|${textCardText(post, p.target)}',
  ].join('\n');
  if (_wordsFitCache.containsKey(key)) {
    final hit = _wordsFitCache.remove(key);
    return _wordsFitCache[key] = hit;
  }
  final fit = _measureWordsFit(post, cards, style, design);
  _wordsFitCache[key] = fit;
  if (_wordsFitCache.length > 16) _wordsFitCache.remove(_wordsFitCache.keys.first);
  return fit;
}

/// The last measurements of [_wordsFitOf], oldest first.
final Map<String, TextCardWordsFit?> _wordsFitCache = {};

/// How many times [_wordsFitOf] measured, for tests.
@visibleForTesting
int debugTextCardWordsFitMeasurements = 0;

TextCardWordsFit? _measureWordsFit(Post post, List<(TargetPreview, MediaAttachment)> cards, TextCardStyle style, CardDesign? design) {
  debugTextCardWordsFitMeasurements++;
  TextCardWordsFit? shortest;
  for (final (p, m) in cards) {
    final id = p.descriptor.id;
    final text = textCardText(post, p.target);
    if (text.isEmpty) continue;
    final size = textCardSizeOf(m, id);
    final safe = textCardSafeOf(m) ? fullScreenSafeArea(id) : EdgeInsets.zero;
    final byline = textCardShowsHandleOf(m) ? style.bylineFor(p.account.handle ?? p.account.displayName) : null;
    final branded = textCardBrandedOf(m);
    final double asked, drawn;
    var cut = false, dropped = false, handleDropped = false;
    String? fitsAt;
    if (design != null) {
      final picture = textCardParametersOf(m)?['background'] != null;
      ({double size, bool cut, bool dropped, bool handleDropped})? measure(CardDesign d) => CardDesignPainter(
            design: d,
            texts: {CardBlockRole.postText: text, CardBlockRole.handle: byline ?? '', if (!branded) CardBlockRole.signature: ''},
            safe: safe,
            platformId: id,
            // The saved card draws its waveform (renderDesignedTextCard);
            // only whether one is drawn matters for the room.
            waveform: d.waveform.visible ? const [1.0] : null,
            coverShown: cardCoverDrawn(d, picture: picture),
          ).drawnWords(size);
      final measured = measure(design);
      if (measured == null) continue;
      asked = design.wordsSize;
      drawn = measured.size;
      cut = measured.cut;
      dropped = measured.dropped;
      handleDropped = measured.handleDropped;
      // Round 6: advice that is true. Another position is named only when
      // it was measured to show every word on this card.
      if ((cut || dropped) && design.placeWords) {
        for (final position in TextCardTextPosition.values) {
          if (position == design.wordsPosition) continue;
          final other = measure(design.withWordsPosition(position));
          if (other != null && !other.cut && !other.dropped) {
            fitsAt = position.label;
            break;
          }
        }
      }
    } else {
      final words = TextCardPainter(
        text: text,
        theme: textCardThemeOf(m) ?? TextCardTheme.dark,
        byline: byline,
        branded: branded,
        font: textCardFontOf(m).resolve(id),
        safe: safe,
        alignment: textCardAlignmentOf(m),
        customFont: textCardCustomFontOf(m),
        style: style,
      ).measureWords(size);
      asked = style.textSize;
      drawn = words.fitted <= 0 ? 1 : words.drawn / words.fitted;
    }
    // The network with the worst news comes first (words left off, the
    // @handle left off, words cut), then the one where they fall shortest.
    int severity(bool dropped, bool handleDropped, bool cut) => dropped ? 3 : (handleDropped ? 2 : (cut ? 1 : 0));
    final mine = severity(dropped, handleDropped, cut);
    final theirs = shortest == null ? -1 : severity(shortest.dropped, shortest.handleDropped, shortest.cut);
    if (shortest == null || mine > theirs || (mine == theirs && drawn / asked < shortest.drawn / shortest.asked)) {
      shortest = (network: p.descriptor.name, asked: asked, drawn: drawn, cut: cut, dropped: dropped, handleDropped: handleDropped, fitsAt: fitsAt);
    }
  }
  return shortest;
}

/// A network's text card as it will be saved, from its composer stand-in
/// ([placeholder]): the classic card or the card designer's, at the
/// network's shape, no wider than [maxWidth].
class _TextCardPicture extends ConsumerWidget {
  const _TextCardPicture({required this.p, required this.placeholder, this.maxWidth = 300});
  final TargetPreview p;
  final MediaAttachment placeholder;
  final double maxWidth;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nf = context.nf;
    final id = p.descriptor.id;
    final composer = ref.watch(composerProvider);
    final style = textCardStyleOf(placeholder);
    final showsHandle = textCardShowsHandleOf(placeholder);
    final byline = showsHandle ? style.bylineFor(p.account.handle ?? p.account.displayName) : null;
    final size = textCardSizeOf(placeholder, id);
    final background = textCardParametersOf(placeholder)?['background'] != null ? TextCardBackground.tryParse(composer.textCardBackground) : null;
    final safe = textCardSafeOf(placeholder) ? fullScreenSafeArea(id) : EdgeInsets.zero;
    final design = textCardDesignOf(placeholder);
    final text = textCardText(_previewPost(ref), p.target);
    final aspect = size.width / size.height;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: aspect < 1 ? maxWidth * aspect.clamp(0.6, 1.0) : maxWidth),
      child: ClipRRect(
        borderRadius: Radii.rMd,
        child: DecoratedBox(
          key: ValueKey('text-card-picture-$id'),
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(borderRadius: Radii.rMd, border: Border.all(color: nf.hairline)),
          child: design != null
              ? CardDesignView(
                  request: CardPreviewRequest.text(
                      design: design, platformId: id, size: size, safe: safe, text: text, byline: byline, signed: textCardBrandedOf(placeholder), background: background),
                )
              : TextCardView(
                  text: text,
                  theme: textCardThemeOf(placeholder) ?? TextCardTheme.dark,
                  font: textCardFontOf(placeholder).resolve(id),
                  aspect: aspect,
                  byline: byline,
                  branded: textCardBrandedOf(placeholder),
                  safe: safe,
                  alignment: textCardAlignmentOf(placeholder),
                  backdrop: previewBackdrop(ref, background),
                  customFont: textCardCustomFontOf(placeholder),
                  style: style,
                ),
        ),
      ),
    );
  }
}

/// 1.3.3: the text card's master editor, above the previews when two or more
/// networks get a text card: one card and one set of controls for all of
/// them, so the card is the same everywhere without editing each network's
/// (or saving one network's card as an image to post elsewhere). It says
/// what still differs between the networks (the signature, the @handle, the
/// text going along, the font "each network's own" becomes) and makes them
/// match in one tap. Each network's own controls under its preview stay for
/// exceptions, and each card keeps its network's shape. Open on a computer;
/// on a phone it starts folded to its title and what differs, so the
/// networks' previews stay in view.
class TextCardMasterPanel extends ConsumerStatefulWidget {
  const TextCardMasterPanel({super.key, required this.previews});

  /// The previews that show a text card ([withCards]).
  final List<TargetPreview> previews;

  /// The previews of [all] whose (first part's) picture is a text card.
  static List<TargetPreview> withCards(List<TargetPreview> all) => [
        for (final p in all)
          if (_textCardOf(p.variant.mediaOfPart(0)) != null) p,
      ];

  /// The networks the panel sets, one per platform: two accounts on one
  /// network share that network's card settings.
  static List<(TargetPreview, MediaAttachment)> _cardsByNetwork(List<TargetPreview> previews) {
    final byNetwork = <String, (TargetPreview, MediaAttachment)>{};
    for (final p in previews) {
      final card = _textCardOf(p.variant.mediaOfPart(0));
      if (card != null) byNetwork.putIfAbsent(p.descriptor.id, () => (p, card));
    }
    return byNetwork.values.toList();
  }

  @override
  ConsumerState<TextCardMasterPanel> createState() => _TextCardMasterPanelState();

  /// Every network's card the same: the signature, the @handle and the text
  /// going along as most networks have them, and one font (the face most
  /// networks are drawn in) for "each network's own". Remembered in Settings
  /// like the per-network controls.
  static void _match(WidgetRef ref, List<(TargetPreview, MediaAttachment)> cards, {required bool fontsDiffer}) {
    final composer = ref.read(composerProvider.notifier);
    final withText = ref.read(composerProvider).textCardWithText;
    final ids = [for (final (p, _) in cards) p.descriptor.id];
    final signed = _most(cards.map((c) => textCardBrandedOf(c.$2)));
    final handle = _most(cards.map((c) => textCardShowsHandleOf(c.$2)));
    final alongside = _most(cards.map((c) => withText[c.$1.descriptor.id] ?? true));
    for (final id in ids) {
      composer
        ..setTextCardBranded(id, signed)
        ..setTextCardHandle(id, handle)
        ..setTextCardWithText(id, alongside);
    }
    TextCardFont? one;
    if (fontsDiffer) {
      final counts = <TextCardFont, int>{};
      for (final (p, m) in cards) {
        counts.update(textCardFontOf(m).resolve(p.descriptor.id), (n) => n + 1, ifAbsent: () => 1);
      }
      one = counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
      composer.setTextCardFont(one);
    }
    ref.read(settingsProvider.notifier).update((x) => x.copyWith(
          textCardPlainPlatforms: signed ? x.textCardPlainPlatforms.where((p) => !ids.contains(p)).toList() : {...x.textCardPlainPlatforms, ...ids}.toList(),
          textCardHandleHiddenPlatforms:
              handle ? x.textCardHandleHiddenPlatforms.where((p) => !ids.contains(p)).toList() : {...x.textCardHandleHiddenPlatforms, ...ids}.toList(),
          textCardFont: one,
          textCardCustomFont: one == null ? null : const {},
        ));
  }

  /// Whether at least half of [values] are true.
  static bool _most(Iterable<bool> values) => values.where((v) => v).length * 2 >= values.length;
}

class _TextCardMasterPanelState extends ConsumerState<TextCardMasterPanel> {
  /// Unfolded; null until the screen's width is known.
  bool? _open;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _open ??= MediaQuery.sizeOf(context).width >= 700;
  }

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final composer = ref.watch(composerProvider);
    final cards = TextCardMasterPanel._cardsByNetwork(widget.previews);
    final open = _open ?? true;
    if (cards.length < 2) return const SizedBox.shrink();
    final (first, firstCard) = cards.first;
    final ids = [for (final (p, _) in cards) p.descriptor.id];
    bool withTextOf(TargetPreview p) => composer.textCardWithText[p.descriptor.id] ?? true;
    // True or false when every network agrees; null when they differ.
    bool? together(bool Function((TargetPreview, MediaAttachment)) value) {
      final values = {for (final c in cards) value(c)};
      return values.length == 1 ? values.single : null;
    }

    final branded = together((c) => textCardBrandedOf(c.$2));
    final showsHandle = together((c) => textCardShowsHandleOf(c.$2));
    final withText = together((c) => withTextOf(c.$1));
    // The theme, font, alignment, background and design are the post's, on
    // every card alike: the first card carries them.
    final theme = textCardThemeOf(firstCard) ?? TextCardTheme.dark;
    final font = textCardFontOf(firstCard);
    final customFont = textCardCustomFontOf(firstCard);
    final alignment = textCardAlignmentOf(firstCard);
    final design = textCardDesignOf(firstCard);
    final background = textCardParametersOf(firstCard)?['background'] != null ? TextCardBackground.tryParse(composer.textCardBackground) : null;
    // "Each network's own" font is a different face per network; a design
    // picks its fonts itself.
    final fontsDiffer = design == null && customFont == null && {for (final (p, _) in cards) font.resolve(p.descriptor.id)}.length > 1;
    String names(Iterable<(TargetPreview, MediaAttachment)> of) => [for (final (p, _) in of) p.descriptor.name].join(', ');
    final differences = [
      if (branded == null) 'no signature on ${names(cards.where((c) => !textCardBrandedOf(c.$2)))}',
      if (showsHandle == null) 'no @handle on ${names(cards.where((c) => !textCardShowsHandleOf(c.$2)))}',
      if (withText == null) 'the card goes alone to ${names(cards.where((c) => !withTextOf(c.$1)))}',
      if (fontsDiffer) "each network's own font",
    ];

    final text = textCardText(_previewPost(ref), first.target);
    // 1.3.5: cards. The style is the post's, on every card alike; its own
    // @handle replaces every network's.
    final style = textCardStyleOf(firstCard);
    final byline = style.bylineFor(first.account.handle ?? first.account.displayName);
    final ownHandles = {for (final (p, _) in cards) p.account.handle ?? p.account.displayName}.toList();
    // The master card: square, with what most networks show; at its own
    // shape when it has one (1.4.3).
    final size = (design == null ? style.shape.size : null) ?? const Size(1080, 1080);
    final signed = branded ?? TextCardMasterPanel._most(cards.map((c) => textCardBrandedOf(c.$2)));
    final handle = showsHandle ?? TextCardMasterPanel._most(cards.map((c) => textCardShowsHandleOf(c.$2)));
    final picture = design != null
        ? CardDesignView(
            request: CardPreviewRequest.text(
              design: design,
              platformId: first.descriptor.id,
              size: size,
              text: text,
              byline: handle ? byline : null,
              signed: signed,
              background: background,
            ),
          )
        : TextCardView(
            text: text,
            theme: theme,
            font: font.resolve(null),
            aspect: size.width / size.height,
            byline: handle ? byline : null,
            branded: signed,
            alignment: alignment,
            backdrop: previewBackdrop(ref, background),
            customFont: customFont,
            style: style,
          );

    return NfCard(
      key: const Key('text-card-master'),
      padding: const EdgeInsets.all(Space.md + 2),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Icon(Icons.layers_outlined, size: 20, color: nf.accent),
          const SizedBox(width: Space.sm + 2),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('Text card for every network', style: context.text.titleSmall),
              Text(
                differences.isEmpty
                    ? 'The same card on all ${cards.length} networks, each at its own shape'
                    : 'Changes here go to all ${cards.length} networks; each network\'s own are under its preview',
                style: context.text.bodySmall?.copyWith(color: nf.textFaint, fontSize: 11.5),
              ),
            ]),
          ),
          ToolButton(
            key: const Key('text-card-master-toggle'),
            icon: open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
            tooltip: open ? 'Fold the editor' : 'Edit the card of every network',
            onPressed: () => setState(() => _open = !open),
            size: 34,
          ),
        ]),
        if (open) ...[
          const SizedBox(height: Space.md),
          LayoutBuilder(builder: (context, box) {
            final preview = Center(
              child: SizedBox(
                key: const Key('text-card-master-preview'),
                // A landscape card gets the column's whole width.
                width: size.width > size.height ? 300 : 220,
                child: ClipRRect(
                  borderRadius: Radii.rMd,
                  child: DecoratedBox(
                    position: DecorationPosition.foreground,
                    decoration: BoxDecoration(borderRadius: Radii.rMd, border: Border.all(color: nf.hairline)),
                    child: picture,
                  ),
                ),
              ),
            );
            final pills = Center(
              child: _CardStylePicker(
                key: const ValueKey('text-card-style-master'),
                current: theme,
                font: font,
                customFont: customFont,
                platform: first.descriptor,
                branded: branded,
                text: text,
                byline: byline,
                alignment: alignment,
                showsHandle: showsHandle,
                background: background,
                withText: withText,
                design: design,
                networks: ids,
                style: style,
              ),
            );
            // 1.3.5: cards. The @handle written on every card, and the
            // words' size, colours, spacing, place and margins.
            final editor = TextCardStyleEditor(
              key: const ValueKey('text-card-master-style-editor'),
              keyPrefix: 'text-card-master-style',
              master: true,
              ownHandles: ownHandles,
              where: 'every network',
              theme: theme,
              handleHiddenOn: showsHandle == null ? [for (final (p, m) in cards) if (!textCardShowsHandleOf(m)) p.descriptor.name] : const [],
              handleShownNowhere: showsHandle == false,
              background: background,
              design: design,
              wordsFit: () => _wordsFitOf(_previewPost(ref), cards, composer.textCardStyle, design),
            );
            // With room (a tablet, or a computer window that shows the
            // previews on their own), the card and its pills stay in view
            // beside the editor, as in a design tool; else one column.
            if (box.maxWidth >= 680) {
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                  width: 300,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [preview, const SizedBox(height: Space.md), pills]),
                ),
                const SizedBox(width: Space.lg),
                Expanded(
                  child: DecoratedBox(
                    decoration: BoxDecoration(border: Border(left: BorderSide(color: nf.border))),
                    child: Padding(padding: const EdgeInsets.only(left: Space.lg), child: editor),
                  ),
                ),
              ]);
            }
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              preview,
              const SizedBox(height: Space.sm),
              pills,
              const SizedBox(height: Space.sm),
              Divider(height: 1, color: nf.border),
              editor,
            ]);
          }),
        ],
        if (differences.isNotEmpty) ...[
          const SizedBox(height: Space.md),
          Container(
            padding: const EdgeInsets.fromLTRB(Space.md, Space.sm, Space.sm, Space.sm),
            decoration: BoxDecoration(color: nf.surfaceSunken, borderRadius: Radii.rMd, border: Border.all(color: nf.border)),
            child: Row(children: [
              Icon(Icons.compare_arrows_rounded, size: 18, color: nf.textMuted),
              const SizedBox(width: Space.sm),
              Expanded(
                child: Text('Not the same everywhere: ${differences.join('; ')}.', style: context.text.bodySmall?.copyWith(color: nf.textMuted)),
              ),
              const SizedBox(width: Space.sm),
              TextButton(
                key: const Key('text-card-match'),
                onPressed: () => TextCardMasterPanel._match(ref, cards, fontsDiffer: fontsDiffer),
                child: const Text('Make them match'),
              ),
            ]),
          ),
        ],
      ]),
    );
  }
}

/// A photo in a network's frame as the network will show it: fitted (the
/// whole photo on a blur or colour fill, or cut to the frame), letterboxed on
/// black (TikTok, for a photo NEFORUM leaves as it is), or filling the frame.
class _PreviewPhoto extends ConsumerWidget {
  const _PreviewPhoto({required this.photo, required this.original, required this.mode, required this.frameAspect, required this.letterbox});

  final MediaAttachment photo;

  /// The photo the user attached, when [photo] is the stand-in for a fitted copy.
  final MediaAttachment? original;
  final PhotoFitMode mode;
  final double frameAspect;
  final bool letterbox;

  @override
  Widget build(BuildContext context, WidgetRef ref) => LayoutBuilder(builder: (context, box) => _photo(context, ref, box));

  Widget _photo(BuildContext context, WidgetRef ref, BoxConstraints box) {
    final storage = ref.read(servicesProvider).storage;
    final source = original ?? photo;
    int? decode(BoxFit fit) => previewDecodeWidth(box, source.aspectRatio, fit, MediaQuery.devicePixelRatioOf(context));
    if (original != null && (mode == PhotoFitMode.pad || mode == PhotoFitMode.color)) {
      final vertical = (source.aspectRatio ?? frameAspect) > frameAspect;
      final Widget background;
      if (mode == PhotoFitMode.color) {
        final edges = ref.watch(photoEdgeColoursProvider((source.path, vertical))).value;
        background = edges == null
            ? const ColoredBox(color: Colors.black)
            : DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: vertical ? Alignment.topCenter : Alignment.centerLeft,
                    end: vertical ? Alignment.bottomCenter : Alignment.centerRight,
                    colors: [Color(0xFF000000 | edges.start), Color(0xFF000000 | edges.end)],
                  ),
                ),
              );
      } else {
        background = ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 18, sigmaY: 18, tileMode: TileMode.clamp),
          child: storage.image(source.path, fit: BoxFit.cover, cacheWidth: 120),
        );
      }
      return Stack(fit: StackFit.expand, children: [background, storage.image(source.path, fit: BoxFit.contain, cacheWidth: decode(BoxFit.contain))]);
    }
    if (original == null && letterbox) {
      return ColoredBox(color: Colors.black, child: storage.image(source.path, fit: BoxFit.contain, cacheWidth: decode(BoxFit.contain)));
    }
    return storage.image(source.path, fit: BoxFit.cover, cacheWidth: decode(BoxFit.cover));
  }
}

/// 1.5: the width to decode a photo of [aspect] at to show it in [box] with
/// [fit], in pixels: a 12-megapixel photo takes 48 MB decoded whole, for each
/// network's preview. Null (whole) when the box or the photo's shape is not
/// known.
@visibleForTesting
int? previewDecodeWidth(BoxConstraints box, double? aspect, BoxFit fit, double pixelRatio) {
  if (aspect == null || aspect <= 0 || !box.hasBoundedWidth || !box.hasBoundedHeight || box.maxWidth <= 0 || box.maxHeight <= 0) return null;
  final byHeight = box.maxHeight * aspect;
  final width = fit == BoxFit.cover ? math.max(box.maxWidth, byHeight) : math.min(box.maxWidth, byHeight);
  return math.max(1, (width * pixelRatio).ceil());
}

/// Under a photo for Instagram or TikTok: write the caption on it (the pill
/// opens the caption editor), and fit photos to the whole frame. Both are
/// remembered for the network. Under a single photo on a network that takes
/// text cards: set the words on a card over the photo instead.
class _PhotoOptions extends ConsumerWidget {
  const _PhotoOptions({required this.platform, required this.variant, required this.captionOn, this.cardPhoto});
  final PlatformDescriptor platform;
  final PostVariant variant;
  final bool captionOn;

  /// The photo the user attached, when it can become the text card's
  /// background.
  final MediaAttachment? cardPhoto;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = platform.id;
    final settings = ref.watch(settingsProvider);
    final frame = fullFrameAspect(id, variant);
    final fills = settings.fillsFrame(id);
    return Wrap(spacing: Space.xs, runSpacing: Space.xs, alignment: WrapAlignment.center, children: [
      if (kCaptionPhotoPlatforms.contains(id))
        _optionPill(
          context,
          selected: captionOn,
          label: 'Caption on photo',
          tooltip: captionOn
              ? 'Your caption is written on the first photo; tap to change how, or to turn it off'
              : 'Write your caption on the first photo, in ${platform.name}\'s own font, or in a block above it',
          leading: const Icon(Icons.subtitles_outlined),
          onTap: () {
            if (!captionOn) {
              ref.read(composerProvider.notifier).setCaptionOnPhoto(id, true);
              ref.read(settingsProvider.notifier).update((x) => x.copyWith(captionPhotoPlatforms: {...x.captionPhotoPlatforms, id}.toList()));
            }
            showCaptionEditorSheet(context, platformId: id);
          },
        ),
      if (cardPhoto != null)
        _optionPill(
          context,
          selected: null,
          label: 'Text card on this photo',
          tooltip: 'Set your words large on a card, with this photo blurred behind them',
          leading: const Icon(Icons.text_fields_rounded),
          onTap: () => ref.read(composerProvider.notifier).setTextCardBackground(TextCardBackground(photo: cardPhoto!).toJson()),
        ),
      if (frame != null)
        _optionPill(
          context,
          selected: fills,
          label: 'Fill the ${PhotoFit.ratioLabel(frame)} frame',
          tooltip: fills
              ? 'Photos are fitted to ${platform.name}\'s whole ${PhotoFit.ratioLabel(frame)} frame (Settings > Photos sets how); tap to leave their shape'
              : 'Fit photos to ${platform.name}\'s whole ${PhotoFit.ratioLabel(frame)} frame, so nothing is cut off',
          leading: const Icon(Icons.fit_screen_outlined),
          onTap: () => ref.read(settingsProvider.notifier).update((x) => x.copyWith(
                fillFramePlatforms: fills ? x.fillFramePlatforms.where((p) => p != id).toList() : {...x.fillFramePlatforms, id}.toList(),
              )),
        ),
    ]);
  }
}

/// Under a video for Instagram or TikTok: put the caption in a block above
/// the video (the pill turns it on in that placement and opens the caption
/// editor). Videos take the caption only as a block above them.
class _VideoCaptionOption extends ConsumerWidget {
  const _VideoCaptionOption({required this.platform, required this.captionOn});
  final PlatformDescriptor platform;
  final bool captionOn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = platform.id;
    return _optionPill(
      context,
      selected: captionOn,
      label: 'Caption above video',
      tooltip: captionOn
          ? 'Your caption is in a block above the video, which NEFORUM puts in ${platform.name}\'s 9:16 frame; tap to change it, or to turn it off'
          : 'Put your caption in a block above the video, in ${platform.name}\'s 9:16 frame',
      leading: const Icon(Icons.subtitles_outlined),
      onTap: () {
        final composer = ref.read(composerProvider.notifier);
        final settings = ref.read(settingsProvider);
        if (!captionOn) {
          composer.setCaptionOnPhoto(id, true);
          ref.read(settingsProvider.notifier).update((x) => x.copyWith(captionPhotoPlatforms: {...x.captionPhotoPlatforms, id}.toList()));
          final style = captionStyleFor(ref.read(composerProvider).captionStyle, settings);
          if (style.placement != CaptionPlacement.blockAbove) {
            composer.setCaptionStyle(style.copyWith(placement: CaptionPlacement.blockAbove).toJson());
          }
        }
        showCaptionEditorSheet(context, platformId: id);
      },
    );
  }
}

/// A small toggle pill, as under text cards (1.4.3: [OptionPill], filled
/// and checked while on). A null [selected] is a plain action.
Widget _optionPill(BuildContext context,
        {required bool? selected, required Widget leading, required String label, required VoidCallback? onTap, String? tooltip}) =>
    OptionPill(selected: selected, leading: leading, label: label, onTap: onTap, tooltip: tooltip);

/// Under a text card: black-on-white or white-on-black, the font, the
/// alignment, the NEFORUM signature and the @handle on or off for this
/// network, a colour or photo background, and saving the card as an image.
/// With [networks] (the master editor, [TextCardMasterPanel]) the signature,
/// the @handle and "Post text too" are set for every one of those networks
/// at once, and a null one is on for some of them only. Under one network's
/// card, "Text & @handle…" (1.3.5) opens the [TextCardStyleEditor] the
/// master editor shows inline.
class _CardStylePicker extends ConsumerStatefulWidget {
  const _CardStylePicker({
    super.key,
    required this.current,
    required this.font,
    this.customFont,
    required this.platform,
    required this.branded,
    required this.text,
    required this.byline,
    required this.alignment,
    required this.showsHandle,
    required this.background,
    required this.withText,
    this.design,
    this.networks,
    this.style = TextCardStyle.classic,
    this.accountId,
  });
  final TextCardTheme current;
  final TextCardFont font;

  /// 1.3.1: cards. The installed or imported font drawn instead of [font].
  final CaptionFont? customFont;

  /// The network whose card this is; for the master editor, the first
  /// network, whose card the background sheet shows.
  final PlatformDescriptor platform;
  final bool? branded;
  final String text;
  final String byline;
  final TextCardAlignment alignment;
  final bool? showsHandle;
  final TextCardBackground? background;

  /// The post's text goes along with the card on this network.
  final bool? withText;

  /// 1.3.1: cards. The card designer's design the card is drawn from; null
  /// for the classic card.
  final CardDesign? design;

  /// 1.3.3: the master editor's networks (platform ids); null for one
  /// network's own controls.
  final List<String>? networks;

  /// 1.3.5: cards. The post's style, drawn on the saved image too.
  final TextCardStyle style;

  /// 1.3.5: cards. The account whose preview this is, for the "Text &
  /// @handle" sheet; null in the master editor, which shows the editor
  /// inline.
  final String? accountId;

  @override
  ConsumerState<_CardStylePicker> createState() => _CardStylePickerState();
}

class _CardStylePickerState extends ConsumerState<_CardStylePicker> {
  bool _saving = false;

  Future<void> _save(BuildContext buttonContext) async {
    final box = buttonContext.findRenderObject() as RenderBox?;
    final origin = box == null ? null : windowRectOf(buttonContext, box);
    setState(() => _saving = true);
    TextCardBackdrop? backdrop;
    try {
      final background = widget.background;
      if (background != null) {
        backdrop = await decodeTextCardBackdrop(await ref.read(servicesProvider).storage.readMedia(background.photo.path), background);
      }
      final customFont = widget.customFont;
      if (customFont != null) await prepareCaptionFont(ref.read(servicesProvider).storage, customFont);
      final design = widget.design;
      final bytes = design != null
          ? await CardPreviewRequest.text(
              design: design,
              platformId: widget.platform.id,
              size: textCardSize(widget.platform.id),
              safe: textCardSafeArea(widget.platform.id),
              text: widget.text,
              byline: widget.showsHandle == true ? widget.byline : null,
              signed: widget.branded ?? true,
              background: background,
            ).render(ref.read(servicesProvider).storage)
          : await renderTextCardJpeg(
        text: widget.text,
        theme: widget.current,
        // 1.4.3: cards. A card of its own shape is saved at that shape, as
        // the card itself, to post anywhere.
        size: widget.style.shape.size ?? textCardSize(widget.platform.id),
        byline: widget.showsHandle == true ? widget.byline : null,
        branded: widget.branded ?? true,
        font: widget.font.resolve(widget.platform.id),
        safe: widget.style.shape.size != null ? EdgeInsets.zero : textCardSafeArea(widget.platform.id),
        alignment: widget.alignment,
        backdrop: backdrop,
        customFont: widget.customFont,
        style: widget.style,
      );
      final stamp = DateFormat('yyyy-MM-dd HHmm').format(DateTime.now());
      final r = await FileExport.save(
        'Text cards',
        [ExportFile('NEFORUM card - ${widget.platform.name} - $stamp.jpg', bytes, mimeType: 'image/jpeg')],
        shareOrigin: origin,
      );
      if (mounted && r.paths.isNotEmpty) {
        showToast(context, 'Card saved to ${r.location}', icon: Icons.download_done_rounded);
      }
    } on Object catch (e) {
      if (mounted) showToast(context, 'Could not save the card: $e', icon: Icons.error_outline_rounded);
    } finally {
      backdrop?.dispose();
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    // 1.4.3: clear selected state. A null [selected] is a plain action.
    Widget pill({Key? key, required bool? selected, required Widget leading, required String label, required VoidCallback? onTap, String? tooltip}) =>
        OptionPill(key: key, selected: selected, leading: leading, label: label, onTap: onTap, tooltip: tooltip);

    // A colour of the card's own (1.3.5) is neither theme; picking one puts
    // the theme's colours back.
    Widget themeOption(TextCardTheme t) => pill(
          selected: t == widget.current && !widget.style.hasCardColours,
          label: t.label,
          leading: Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(color: t.background, shape: BoxShape.circle, border: Border.all(color: nf.borderStrong)),
            alignment: Alignment.center,
            child: Container(width: 6, height: 6, decoration: BoxDecoration(color: t.foreground, shape: BoxShape.circle)),
          ),
          onTap: () {
            ref.read(composerProvider.notifier).setTextCardTheme(t);
            final s = ref.read(settingsProvider);
            if (s.textCardTheme != t) ref.read(settingsProvider.notifier).update((x) => x.copyWith(textCardTheme: t));
          },
        );

    // The master editor names no network: "Each network's own" there.
    final master = widget.networks != null;
    final ids = widget.networks ?? [widget.platform.id];
    final where = master ? 'every network' : widget.platform.name;
    final keyPrefix = master ? 'text-card-master' : 'text-card';
    Widget fontOption(TextCardFont f) => pill(
          selected: widget.customFont == null && f == widget.font,
          label: switch (f) {
            TextCardFont.original => 'Inter',
            TextCardFont.platform => master ? "Each network's own" : "${widget.platform.name}'s own",
            _ => f.label,
          },
          tooltip: f == TextCardFont.original ? "NEFORUM's original font (Inter)" : 'Set the words in ${f.label}',
          leading: Text('Aa',
              style: TextStyle(
                  fontFamily: f.resolve(master ? null : widget.platform.id).family,
                  fontFamilyFallback: f.resolve(master ? null : widget.platform.id).fallback,
                  fontWeight: f.resolve(master ? null : widget.platform.id).weight,
                  fontVariations: f.resolve(master ? null : widget.platform.id).variations,
                  fontSize: 12,
                  height: 1)),
          onTap: () {
            ref.read(composerProvider.notifier).setTextCardFont(f);
            final s = ref.read(settingsProvider);
            if (s.textCardFont != f || s.textCardCustomFont.isNotEmpty) {
              ref.read(settingsProvider.notifier).update((x) => x.copyWith(textCardFont: f, textCardCustomFont: const {}));
            }
          },
        );

    final background = widget.background;
    final designed = widget.design != null;
    final branded = widget.branded, showsHandle = widget.showsHandle, withText = widget.withText;
    // An on/off for [ids]: on for all, off for all, or (null) mixed.
    IconData mixedIcon(bool? on, IconData onIcon, IconData offIcon) => on == null ? Icons.indeterminate_check_box_outlined : (on ? onIcon : offIcon);
    return Wrap(spacing: Space.xs, runSpacing: Space.xs, alignment: WrapAlignment.center, children: [
      // 1.3.1: cards. Every layer, font and colour of the card, in the designer.
      pill(
        key: Key('$keyPrefix-design'),
        selected: designed,
        label: designed ? 'Design: ${cardTemplateLabel(widget.design!)}' : 'Design card…',
        tooltip: 'Templates, backgrounds, gradients, patterns, a framed photo and every text block, with any font',
        leading: const Icon(Icons.palette_outlined),
        onTap: () => showCardDesignerSheet(context, kind: CardKind.text),
      ),
      // The classic card's own choices; a design sets all of them itself.
      if (!designed && background == null) for (final t in TextCardTheme.values) themeOption(t),
      if (!designed) for (final f in TextCardFont.values) fontOption(f),
      // 1.3.1: cards. Any installed or imported font, from the caption's picker.
      if (!designed) pill(
        key: Key('$keyPrefix-font-more'),
        selected: widget.customFont != null,
        label: widget.customFont?.family ?? 'More fonts…',
        tooltip: 'Set the words in a font installed on this device, or in a font file you import',
        leading: const Icon(Icons.font_download_outlined),
        onTap: () async {
          final choice = await showFontChoiceSheet(context,
              current: FontChoice(widget.font, widget.customFont), platformId: widget.platform.id, title: 'Text card font');
          if (choice == null) return;
          final custom = choice.customFont;
          final composer = ref.read(composerProvider.notifier);
          // Remembered as the default, like the built-in fonts.
          if (custom == null) {
            composer.setTextCardFont(choice.font);
            ref.read(settingsProvider.notifier).update((x) => x.copyWith(textCardFont: choice.font, textCardCustomFont: const {}));
          } else {
            composer.setTextCardCustomFont(custom);
            ref.read(settingsProvider.notifier).update((x) => x.copyWith(textCardCustomFont: custom.toJson()));
          }
        },
      ),
      if (!designed) PopupMenuButton<TextCardAlignment>(
        tooltip: 'Alignment: ${widget.alignment.label}',
        initialValue: widget.alignment,
        position: PopupMenuPosition.under,
        onSelected: (a) {
          ref.read(composerProvider.notifier).setTextCardAlignment(a);
          final s = ref.read(settingsProvider);
          if (s.textCardAlignment != a) ref.read(settingsProvider.notifier).update((x) => x.copyWith(textCardAlignment: a));
        },
        itemBuilder: (_) => [
          for (final a in TextCardAlignment.values)
            PopupMenuItem(
              value: a,
              child: Row(children: [
                Icon(a.icon, size: 18),
                const SizedBox(width: Space.sm),
                Flexible(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(a.label),
                    Text(a.description, style: context.text.bodySmall),
                  ]),
                ),
              ]),
            ),
        ],
        child: pill(
          selected: null,
          label: widget.alignment.label,
          leading: Icon(widget.alignment.icon),
          onTap: null,
        ),
      ),
      pill(
        key: Key('$keyPrefix-signature'),
        selected: branded == true,
        label: 'NEFORUM signature',
        tooltip: switch (branded) {
          true => 'Signature on: tap for a plain card on $where',
          false => master ? 'Plain cards: tap to add the NEFORUM signature on every network' : 'Plain card: tap to add the NEFORUM signature',
          null => 'On some networks only: tap to put the NEFORUM signature on every network',
        },
        leading: Icon(mixedIcon(branded, Icons.verified_rounded, Icons.do_not_disturb_on_outlined)),
        onTap: () {
          final on = branded != true;
          final composer = ref.read(composerProvider.notifier);
          for (final n in ids) {
            composer.setTextCardBranded(n, on);
          }
          // Remember it for these networks from now on.
          ref.read(settingsProvider.notifier).update((x) => x.copyWith(
                textCardPlainPlatforms: on ? x.textCardPlainPlatforms.where((p) => !ids.contains(p)).toList() : {...x.textCardPlainPlatforms, ...ids}.toList(),
              ));
        },
      ),
      pill(
        key: Key('$keyPrefix-handle'),
        selected: showsHandle == true,
        label: 'Show @handle',
        tooltip: switch (showsHandle) {
          true => master
              ? 'Your handle is on every card: tap to leave it off everywhere'
              : 'Your handle (${widget.byline}) is on the card: tap to leave it off on ${widget.platform.name}',
          false => master ? 'Tap to put your handle on every card' : 'Tap to put your handle (${widget.byline}) on the card',
          null => 'On some networks only: tap to put your handle on every card',
        },
        leading: Icon(mixedIcon(showsHandle, Icons.alternate_email_rounded, Icons.alternate_email_rounded)),
        onTap: () {
          final on = showsHandle != true;
          final composer = ref.read(composerProvider.notifier);
          for (final n in ids) {
            composer.setTextCardHandle(n, on);
          }
          // Remember it for these networks from now on.
          ref.read(settingsProvider.notifier).update((x) => x.copyWith(
                textCardHandleHiddenPlatforms:
                    on ? x.textCardHandleHiddenPlatforms.where((p) => !ids.contains(p)).toList() : {...x.textCardHandleHiddenPlatforms, ...ids}.toList(),
              ));
        },
      ),
      pill(
        key: Key('$keyPrefix-with-text'),
        selected: withText == true,
        label: 'Post text too',
        tooltip: switch (withText) {
          true => 'Your text goes out with the card on $where: tap to post the card alone (its description keeps your words)',
          false => 'Only the card goes to $where: tap to post your text with it',
          null => 'Some networks get the card alone: tap to post your text with the card everywhere',
        },
        leading: Icon(mixedIcon(withText, Icons.notes_rounded, Icons.image_outlined)),
        onTap: () {
          final on = withText != true;
          final composer = ref.read(composerProvider.notifier);
          for (final n in ids) {
            composer.setTextCardWithText(n, on);
          }
        },
      ),
      pill(
        selected: background != null,
        label: background == null ? 'Background: colour' : 'Background: photo',
        tooltip: 'A plain colour, or your words over a photo',
        leading: Icon(background == null ? Icons.format_color_fill_rounded : Icons.image_outlined),
        onTap: () => showCardBackgroundSheet(
          context,
          CardLook(
            platform: widget.platform,
            text: widget.text,
            theme: widget.current,
            font: widget.font,
            branded: branded ?? true,
            alignment: widget.alignment,
            byline: showsHandle == true ? widget.byline : null,
            customFont: widget.customFont,
          ),
        ),
      ),
      // 1.3.5: cards. The @handle written on the card and the words' size,
      // colours, spacing, place and margins; inline in the master editor.
      if (!master && widget.accountId != null)
        pill(
          key: Key('$keyPrefix-text-style'),
          selected: !widget.style.isClassic,
          label: 'Text & @handle…',
          tooltip: 'Your own @handle on the card, its size and corner, and the size, colours, line spacing, place and margins of the words',
          leading: const Icon(Icons.tune_rounded),
          onTap: () => _showTextCardStyleSheet(context, accountId: widget.accountId!),
        ),
      // Each network saves its own card, at its own shape.
      if (!master) Builder(
        builder: (bc) => pill(
          selected: null,
          label: _saving ? 'Saving…' : 'Save image',
          tooltip: 'Save this card as a JPEG (Downloads on a computer, the share sheet on a phone)',
          leading: const Icon(Icons.download_rounded),
          onTap: _saving || widget.text.isEmpty ? null : () => _save(bc),
        ),
      ),
    ]);
  }
}

/// A poll or quiz the way YouTube shows it: one outlined row per answer (the
/// correct quiz answer ticked), or captioned images for an image poll.
class PollPreview extends StatelessWidget {
  const PollPreview({super.key, required this.poll, this.media = const []});
  final PostPoll poll;
  final List<MediaAttachment> media;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final options = poll.cleanOptions;
    final correct = poll.isQuiz ? _correctClean(poll) : null;
    final images = media.where((m) => m.isImage).toList();
    final Widget body;
    if (poll.imageOptions) {
      body = LayoutBuilder(builder: (context, c) {
        const gap = 6.0;
        final w = (c.maxWidth - gap) / 2;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (var i = 0; i < options.length; i++)
            SizedBox(
              width: w,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (i < images.length)
                  MediaThumb(images[i], size: w, radius: Radii.rSm)
                else
                  Container(height: w, decoration: BoxDecoration(color: nf.surfaceSunken, borderRadius: Radii.rSm)),
                const SizedBox(height: 4),
                Text(options[i], maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.labelMedium),
              ]),
            ),
        ]);
      });
    } else {
      body = Column(children: [
        for (var i = 0; i < options.length; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: Space.md, vertical: Space.sm),
            decoration: BoxDecoration(
              borderRadius: Radii.rSm,
              border: Border.all(color: correct == i ? nf.success : nf.borderStrong),
              color: correct == i ? nf.successSoft : null,
            ),
            child: Row(children: [
              Expanded(child: Text(options[i], style: context.text.bodyMedium)),
              if (correct == i) Icon(Icons.check_circle_rounded, size: 16, color: nf.success),
            ]),
          ),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      body,
      const SizedBox(height: 2),
      Text(
        poll.isQuiz ? 'Quiz · ${options.length} answers' : '${poll.imageOptions ? 'Image poll' : 'Poll'} · ${options.length} answers',
        style: context.text.bodySmall?.copyWith(color: nf.textFaint),
      ),
      if (poll.isQuiz && (poll.explanation ?? '').trim().isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text('Explanation: ${poll.explanation!.trim()}', style: context.text.bodySmall),
        ),
    ]);
  }

  static int? _correctClean(PostPoll poll) {
    final c = poll.correctIndex;
    if (c == null || c < 0 || c >= poll.options.length || poll.options[c].trim().isEmpty) return null;
    return poll.options.take(c).where((o) => o.trim().isNotEmpty).length;
  }
}
class _Forum extends StatelessWidget {
  const _Forum({required this.p, required this.saved});
  final bool saved;
  final TargetPreview p;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final v = p.variant;
    final community = (v.extra['subreddit'] ?? v.extra['community'] ?? p.account.config['defaultSubreddit'] ?? p.account.config['community'] ?? '') as Object;
    final where = community.toString().isEmpty
        ? (p.descriptor.id == 'reddit' ? 'r/ (pick a subreddit)' : 'Pick a community')
        : (p.descriptor.id == 'reddit' ? 'r/${community.toString().replaceFirst(RegExp(r'^r/'), '')}' : '!$community');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(width: 20, height: 20, decoration: BoxDecoration(color: brandFor(p.descriptor.id).color, shape: BoxShape.circle)),
        const SizedBox(width: Space.sm),
        Flexible(child: Text(where, overflow: TextOverflow.ellipsis, style: context.text.labelMedium)),
        Text('  · ${p.account.handle ?? p.account.displayName}', style: context.text.bodySmall?.copyWith(color: nf.textFaint)),
      ]),
      const SizedBox(height: Space.sm),
      Text(
        (v.title ?? '').isEmpty ? 'Untitled post' : v.title!,
        style: context.text.titleMedium?.copyWith(fontSize: 16.5, color: (v.title ?? '').isEmpty ? nf.textFaint : nf.text),
      ),
      if (saved ? null : _textCardOf(v.media) case final card?) ...[
        const SizedBox(height: Space.sm),
        _TextCardPreview(p: p, placeholder: card),
      ] else if (v.media.isNotEmpty) ...[
        const SizedBox(height: Space.sm),
        MediaGrid(media: v.media),
      ] else if (v.link != null) ...[
        const SizedBox(height: Space.sm),
        _LinkCard(url: v.link!),
      ],
      if (v.text.trim().isNotEmpty) ...[
        const SizedBox(height: Space.sm),
        _PostText(v.text, maxLines: 6),
      ],
    ]);
  }
}

class _Chat extends StatelessWidget {
  const _Chat({required this.p, required this.saved});
  final bool saved;
  final TargetPreview p;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final v = p.variant;
    final brand = brandFor(p.descriptor.id).colorFor(Theme.of(context).brightness);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      AccountAvatar(p.account, size: 32, showBadge: false),
      const SizedBox(width: Space.sm + 2),
      Flexible(
        child: Container(
          padding: const EdgeInsets.all(Space.md),
          decoration: BoxDecoration(
            color: Color.alphaBlend(brand.withValues(alpha: nf.isDark ? 0.16 : 0.07), nf.surfaceSunken),
            borderRadius: BorderRadius.only(
              topRight: Radius.circular(Radii.lg),
              bottomLeft: Radius.circular(Radii.lg),
              bottomRight: Radius.circular(Radii.lg),
              topLeft: Radius.circular(Radii.xs),
            ),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(p.account.displayName, style: context.text.labelMedium?.copyWith(color: brand)),
            if (saved ? null : _textCardOf(v.media) case final card?) ...[
              const SizedBox(height: Space.sm),
              _TextCardPreview(p: p, placeholder: card),
            ] else if (v.media.isNotEmpty) ...[
              const SizedBox(height: Space.sm),
              MediaGrid(media: v.media, maxHeight: 220),
            ],
            const SizedBox(height: Space.xs),
            _PostText(v.isThread ? v.threadParts.join('\n\n') : v.text, empty: v.media.isEmpty),
            const SizedBox(height: Space.xs),
            if (!saved) Align(alignment: Alignment.centerRight, child: Text('now', style: context.text.bodySmall?.copyWith(color: nf.textFaint, fontSize: 10.5))),
          ]),
        ),
      ),
    ]);
  }
}

class _Blog extends StatelessWidget {
  const _Blog({required this.p, required this.saved});
  final bool saved;
  final TargetPreview p;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final v = p.variant;
    final title = (v.title ?? '').isNotEmpty ? v.title! : (v.text.split('\n').firstWhere((l) => l.trim().isNotEmpty, orElse: () => 'Untitled'));
    final words = v.article?.toPlainText() ?? v.text;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (saved ? null : _textCardOf(v.media) case final card?) ...[
        _TextCardPreview(p: p, placeholder: card),
        const SizedBox(height: Space.md),
      ] else if (v.media.isNotEmpty) ...[
        LayoutBuilder(builder: (context, c) => MediaThumb(v.media.first, size: c.maxWidth / 2.2, aspect: 2.2, radius: Radii.rMd)),
        const SizedBox(height: Space.md),
      ],
      Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.headlineSmall?.copyWith(fontSize: 19)),
      // 1.4.4: articles. The subtitle, and the words without their marks.
      if ((v.article?.subtitle ?? '').trim().isNotEmpty)
        Text(v.article!.subtitle!.trim(), maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.titleSmall?.copyWith(color: nf.textMuted)),
      const SizedBox(height: Space.xs),
      Text('By ${p.account.displayName} · ${_readingTime(words)} min read', style: context.text.bodySmall?.copyWith(color: nf.textFaint)),
      const SizedBox(height: Space.sm),
      Text(words.trim().isEmpty ? 'Start writing…' : words, maxLines: 3, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium?.copyWith(color: nf.textMuted)),
      if (v.tags.isNotEmpty) ...[
        const SizedBox(height: Space.sm + 2),
        Wrap(spacing: Space.xs, runSpacing: Space.xs, children: [
          for (final t in v.tags.take(6)) StatusPill(t, dense: true),
        ]),
      ],
    ]);
  }

  static int _readingTime(String text) => (text.split(RegExp(r'\s+')).length / 220).ceil().clamp(1, 999);
}

// ---------------------------------------------------------------------------
// Pieces
// ---------------------------------------------------------------------------

class _PostText extends StatelessWidget {
  const _PostText(this.text, {this.maxLines, this.empty = true});
  final String text;
  final int? maxLines;

  /// Show a placeholder when the text is empty (only if nothing else shows).
  final bool empty;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    if (text.trim().isEmpty) {
      return empty ? Text('Your words appear here', style: context.text.bodyMedium?.copyWith(color: nf.textFaint)) : const SizedBox.shrink();
    }
    final style = context.text.bodyMedium!.copyWith(height: 1.45);
    return RichText(
      maxLines: maxLines,
      overflow: maxLines == null ? TextOverflow.clip : TextOverflow.ellipsis,
      text: TextSpan(style: style, children: highlightSpans(text, style, nf)),
    );
  }
}

class _CwBar extends StatelessWidget {
  const _CwBar({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return Container(
      margin: const EdgeInsets.only(top: Space.xs),
      padding: const EdgeInsets.symmetric(horizontal: Space.sm, vertical: Space.xs),
      decoration: BoxDecoration(color: nf.warningSoft, borderRadius: Radii.rXs),
      child: Row(children: [
        Icon(Icons.warning_amber_rounded, size: 14, color: nf.warning),
        const SizedBox(width: Space.xs),
        Expanded(child: Text(text, style: context.text.labelMedium)),
        Text('Show', style: context.text.labelSmall?.copyWith(color: nf.textMuted)),
      ]),
    );
  }
}

class _LinkCard extends StatelessWidget {
  const _LinkCard({required this.url});
  final String url;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final u = Uri.tryParse(url);
    final host = (u?.host ?? url).replaceFirst('www.', '');
    return Container(
      decoration: BoxDecoration(border: Border.all(color: nf.border), borderRadius: Radii.rMd),
      clipBehavior: Clip.antiAlias,
      child: Row(children: [
        Container(width: 64, height: 64, color: nf.surfaceSunken, child: Icon(Icons.link_rounded, color: nf.textFaint)),
        const SizedBox(width: Space.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(host, style: context.text.labelMedium),
            const SizedBox(height: 2),
            Text(u?.path.isNotEmpty == true ? u!.path : url, maxLines: 1, overflow: TextOverflow.ellipsis, style: monoStyle(context, size: 11)),
          ]),
        ),
        const SizedBox(width: Space.md),
      ]),
    );
  }
}

/// 1-4 media laid out the way most social apps do.
class MediaGrid extends StatelessWidget {
  const MediaGrid({super.key, required this.media, this.maxHeight = 280});
  final List<MediaAttachment> media;
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      const gap = 3.0;
      final shown = media.take(4).toList();
      final extra = media.length - shown.length;
      Widget cell(MediaAttachment m, double cw, double ch, {String? overlay}) => SizedBox(
            width: cw,
            height: ch,
            child: Stack(children: [
              MediaThumb(m, size: ch, aspect: cw / ch, radius: BorderRadius.zero),
              if (overlay != null)
                Positioned.fill(
                  child: Container(
                    color: Colors.black.withValues(alpha: 0.5),
                    alignment: Alignment.center,
                    child: Text(overlay, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                  ),
                ),
            ]),
          );
      final Widget grid;
      switch (shown.length) {
        case 1:
          final a = shown.first.aspectRatio ?? 16 / 9;
          final h = (w / a.clamp(0.75, 2.0)).clamp(120.0, maxHeight);
          grid = cell(shown.first, w, h);
        case 2:
          final h = (w / 2 / 1.0).clamp(100.0, maxHeight * 0.8);
          grid = Row(children: [cell(shown[0], (w - gap) / 2, h), const SizedBox(width: gap), cell(shown[1], (w - gap) / 2, h)]);
        case 3:
          final h = (w * 0.56).clamp(120.0, maxHeight);
          grid = Row(children: [
            cell(shown[0], (w - gap) * 0.6, h),
            const SizedBox(width: gap),
            Column(children: [
              cell(shown[1], (w - gap) * 0.4, (h - gap) / 2),
              const SizedBox(height: gap),
              cell(shown[2], (w - gap) * 0.4, (h - gap) / 2),
            ]),
          ]);
        default:
          final cw = (w - gap) / 2;
          final ch = (cw * 0.62).clamp(70.0, maxHeight / 2);
          grid = Column(children: [
            Row(children: [cell(shown[0], cw, ch), const SizedBox(width: gap), cell(shown[1], cw, ch)]),
            const SizedBox(height: gap),
            Row(children: [cell(shown[2], cw, ch), const SizedBox(width: gap), cell(shown[3], cw, ch, overlay: extra > 0 ? '+$extra' : null)]),
          ]);
      }
      return ClipRRect(borderRadius: Radii.rMd, child: grid);
    });
  }
}

class _Issues extends StatelessWidget {
  const _Issues({required this.issues});
  final List<ValidationIssue> issues;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final sorted = [...issues]..sort((a, b) => a.severity.index.compareTo(b.severity.index));
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.md, Space.sm, Space.md, Space.sm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final i in sorted.take(5))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(
                switch (i.severity) {
                  IssueSeverity.error => Icons.error_rounded,
                  IssueSeverity.warning => Icons.warning_amber_rounded,
                  IssueSeverity.info => Icons.info_outline_rounded,
                },
                size: 15,
                color: switch (i.severity) {
                  IssueSeverity.error => nf.danger,
                  IssueSeverity.warning => nf.warning,
                  IssueSeverity.info => nf.info,
                },
              ),
              const SizedBox(width: Space.sm),
              Expanded(
                child: Text(
                  i.message,
                  style: context.text.bodySmall?.copyWith(
                    color: i.severity == IssueSeverity.error ? nf.text : nf.textMuted,
                    fontSize: 12,
                  ),
                ),
              ),
            ]),
          ),
        if (sorted.length > 5)
          Text('+${sorted.length - 5} more', style: context.text.bodySmall?.copyWith(color: nf.textFaint)),
      ]),
    );
  }
}
