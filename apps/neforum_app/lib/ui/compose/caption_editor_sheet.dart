import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:neforum_core/neforum_core.dart' hide Visibility;

import '../../media/aligned_text.dart';
import '../../media/caption_fonts.dart';
import '../../media/caption_overlay.dart';
import '../../media/caption_style.dart';
import '../../media/photo_fitter.dart';
import '../../media/text_card.dart';
import '../../state/captioned_photos.dart';
import '../../state/composer.dart';
import '../../state/providers.dart';
import '../../state/settings.dart' show TextCardAlignment;
import '../../theme/tokens.dart';
import '../../widgets/edit_menu.dart';
import '../../widgets/layout.dart' show showToast;
import '../../widgets/selection_marks.dart' show swatchCheck;
import 'emoji_insert.dart';
import 'font_download_sheet.dart';
import 'font_picker_sheet.dart';

/// The colours a colour fill would use around the photo at a path; `.$2` =
/// borders above and below.
final photoEdgeColoursProvider = FutureProvider.autoDispose.family<EdgeColours?, (String, bool)>((ref, key) async {
  final storage = ref.read(servicesProvider).storage;
  return edgeColoursOf(await storage.readMedia(key.$1), vertical: key.$2);
});

/// Pixels across to decode a photo of [aspect] at for a box of [size]: a
/// 12-megapixel photo takes 48 MB decoded whole, for each network's preview.
/// In steps, so a box that is still being sized does not decode it again and
/// again. Null (whole) when the box or the photo's shape is not known.
int? decodeWidthFor(BuildContext context, double? aspect, Size size, BoxFit fit) =>
    previewDecodeWidth(size, aspect, fit, MediaQuery.devicePixelRatioOf(context));

@visibleForTesting
int? previewDecodeWidth(Size size, double? aspect, BoxFit fit, double pixelRatio) {
  if (aspect == null || aspect <= 0 || !size.isFinite || size.isEmpty) return null;
  final byHeight = size.height * aspect;
  final across = fit == BoxFit.contain ? math.min(size.width, byHeight) : math.max(size.width, byHeight);
  return math.max(1, (across * pixelRatio / 64).ceil()) * 64;
}

/// A network's whole frame with the caption in a block above the photo, the
/// way [renderCaptionedPhoto] saves it: the room around the photo filled the
/// way Settings fit photos, under the style's background colour, and the
/// photo scaled to fit below the block (cut to fill it when cropping).
class CaptionBlockFrame extends ConsumerWidget {
  const CaptionBlockFrame(
      {super.key, required this.platformId, required this.photo, required this.text, required this.style, required this.fit, this.frameAspect, this.contentAspect});

  final String platformId;

  /// The photo the user attached; null shows a neutral stand-in.
  final MediaAttachment? photo;
  final String text;
  final CaptionStyle style;
  final PhotoFitMode fit;

  /// The network's frame (width / height), which decides its safe area; null:
  /// the shape this is laid out in.
  final double? frameAspect;

  /// The shape of what goes under the words (a video's, without [photo]);
  /// null: [photo]'s own.
  final double? contentAspect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storage = ref.read(servicesProvider).storage;
    final font = style.font.resolve(platformId);
    // The block's height follows the font: measured again once it loads.
    ref.watch(captionFontReadyProvider(style.customFont));
    final under = contentAspect ?? photo?.aspectRatio;
    final crop = fit == PhotoFitMode.crop;
    return LayoutBuilder(builder: (context, c) {
      final size = Size(c.maxWidth, c.maxHeight);
      // The network's frame, also when the space it is shown in is not quite
      // that shape: the safe area is the network's, as the saved photo's.
      final safe = captionSafeArea(platformId, frameAspect ?? size.width / size.height);
      // Laid out at the size it is saved at, so the lines break alike.
      final u = size.width / 1080;
      final saved = Size(1080, size.height / u);
      final layout = CaptionBlockLayout.measure(text: text, style: style, font: font, frame: saved, safe: safe, contentAspect: under, crop: crop);
      final content = Rect.fromLTRB(layout.content.left * u, layout.content.top * u, layout.content.right * u, layout.content.bottom * u);
      layout.dispose();
      final Widget fill;
      if (photo == null) {
        fill = const DecoratedBox(
          decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF3A3F58), Color(0xFF7A6A8F)])),
        );
      } else if (fit == PhotoFitMode.color) {
        final edges = ref.watch(photoEdgeColoursProvider((photo!.path, true))).value;
        fill = edges == null
            ? const ColoredBox(color: Colors.black)
            : DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF000000 | edges.start), Color(0xFF000000 | edges.end)],
                  ),
                ),
              );
      } else {
        fill = ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 48 * u, sigmaY: 48 * u, tileMode: TileMode.clamp),
          child: storage.image(photo!.path, fit: BoxFit.cover, cacheWidth: 120),
        );
      }
      return Stack(fit: StackFit.expand, children: [
        fill,
        if (style.background != CaptionBackground.none) ColoredBox(color: style.backgroundFill),
        Positioned.fromRect(
          rect: content,
          child: photo != null
              ? storage.image(photo!.path,
                  fit: crop ? BoxFit.cover : BoxFit.contain,
                  cacheWidth: decodeWidthFor(context, photo!.aspectRatio, content.size, crop ? BoxFit.cover : BoxFit.contain))
              : contentAspect != null
                  // A video: where it plays, under the words.
                  ? ColoredBox(
                      color: Colors.black26,
                      child: Center(child: Icon(Icons.play_circle_outline_rounded, size: content.shortestSide * 0.35, color: Colors.white70)),
                    )
                  : const SizedBox.shrink(),
        ),
        FittedBox(
          fit: BoxFit.fill,
          child: SizedBox.fromSize(
            size: saved,
            child: CustomPaint(painter: CaptionBlockPainter(text: text, font: font, style: style, safe: safe, contentAspect: under, crop: crop)),
          ),
        ),
      ]);
    });
  }
}

/// A photo with its caption as it will be saved, for the caption editor and
/// Settings: written over the photo, or in a block above it in the network's
/// frame. Without a photo, a neutral stand-in.
class CaptionPhotoPreview extends ConsumerWidget {
  const CaptionPhotoPreview({super.key, required this.platformId, required this.photo, required this.text, required this.style, this.storyMode = false});

  final String platformId;
  final MediaAttachment? photo;
  final String text;
  final CaptionStyle style;
  final bool storyMode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storage = ref.read(servicesProvider).storage;
    final settings = ref.watch(settingsProvider);
    // Loads the caption's own font; the painter repaints when it is ready.
    ref.watch(captionFontReadyProvider(style.customFont));
    final frame = platformId == 'instagram' && !storyMode ? 4 / 5 : 9 / 16;
    final Widget body;
    final double aspect;
    if (style.placement == CaptionPlacement.blockAbove) {
      aspect = frame;
      body = CaptionBlockFrame(platformId: platformId, photo: photo, text: text, style: style, fit: settings.photoFit, frameAspect: frame);
    } else {
      aspect = photo?.aspectRatio?.clamp(0.5, 1.91).toDouble() ?? frame;
      body = Stack(fit: StackFit.expand, children: [
        if (photo == null)
          const DecoratedBox(
            decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF3A3F58), Color(0xFF7A6A8F)])),
          )
        else
          LayoutBuilder(
            builder: (context, c) => storage.image(photo!.path, fit: BoxFit.cover, cacheWidth: decodeWidthFor(context, photo!.aspectRatio, c.biggest, BoxFit.cover)),
          ),
        CustomPaint(
          painter: CaptionOverlayPainter(text: text, font: style.font.resolve(platformId), style: style, safe: captionSafeArea(platformId, aspect)),
        ),
      ]);
    }
    return AspectRatio(aspectRatio: aspect, child: ClipRRect(borderRadius: Radii.rMd, child: body));
  }
}

/// Opens the caption editor: the style of the caption written on photos, with
/// a live preview. For a post ([defaults] false) it edits the composer's
/// style and the caption switch for each network; with [defaults] it edits
/// the Settings default that new posts start with.
Future<void> showCaptionEditorSheet(BuildContext context, {String? platformId, bool defaults = false}) {
  final sheet = CaptionEditorSheet(platformId: platformId, defaults: defaults);
  if (context.isCompact) {
    return showModalBottomSheet<void>(context: context, isScrollControlled: true, useSafeArea: true, builder: (_) => sheet);
  }
  return showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720, maxHeight: 860), child: sheet),
    ),
  );
}

class CaptionEditorSheet extends ConsumerStatefulWidget {
  const CaptionEditorSheet({super.key, this.platformId, this.defaults = false});

  /// The network whose preview opened the editor; its frame is previewed.
  final String? platformId;
  final bool defaults;

  @override
  ConsumerState<CaptionEditorSheet> createState() => _CaptionEditorSheetState();
}

class _CaptionEditorSheetState extends ConsumerState<CaptionEditorSheet> {
  late CaptionStyle _style;
  late final TextEditingController _words;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsProvider);
    _style = widget.defaults ? CaptionStyle.fromJson(settings.captionStyle) : captionStyleFor(ref.read(composerProvider).captionStyle, settings);
    _words = TextEditingController(text: _style.text ?? '');
  }

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  void _apply(CaptionStyle next) {
    setState(() => _style = next);
    if (widget.defaults) {
      final json = next.copyWith(clearText: true).toJson();
      ref.read(settingsProvider.notifier).update((x) => x.copyWith(captionStyle: json));
    } else {
      ref.read(composerProvider.notifier).setCaptionStyle(next.toJson());
    }
  }

  /// Opens the font picker; the chosen font applies at once.
  Future<void> _pickFont(String platformId) async {
    final next = await showFontPickerSheet(context, style: _style, platformId: platformId);
    if (next != null && mounted) _apply(next);
  }

  void _setCaptionOn(String platformId, bool on) {
    ref.read(composerProvider.notifier).setCaptionOnPhoto(platformId, on);
    // Remembered for the network, as the switch under the preview always was.
    ref.read(settingsProvider.notifier).update((x) => x.copyWith(
          captionPhotoPlatforms: on ? {...x.captionPhotoPlatforms, platformId}.toList() : x.captionPhotoPlatforms.where((p) => p != platformId).toList(),
        ));
  }

  void _wordsChanged(String v) => _apply(v.trim().isEmpty ? _style.copyWith(clearText: true) : _style.copyWith(text: v));

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final settings = ref.watch(settingsProvider);
    final composer = ref.watch(composerProvider);
    final registry = ref.watch(registryProvider);
    final accounts = ref.watch(accountListProvider);
    final platform = widget.platformId ?? 'tiktok';
    final networks = widget.defaults
        ? const <String>[]
        : [
            for (final id in kCaptionPhotoPlatforms)
              if (id == widget.platformId || accounts.any((a) => a.platformId == id && composer.selected.contains(a.id))) id,
          ];
    final post = composer.toPost(id: 'preview', status: PostStatus.draft, now: DateTime.now());
    final caption = widget.defaults ? '' : captionWords(post, PostTarget(accountId: ''));
    final sample = caption.isEmpty ? 'Your caption, on your photo.' : caption;
    final photo = widget.defaults ? null : composer.media.where((m) => m.kind == MediaKind.image).firstOrNull;
    final storyMode = platform == 'instagram' &&
        accounts.any((a) =>
            a.platformId == 'instagram' &&
            composer.selected.contains(a.id) &&
            placementOfExtra(composer.overrides[a.id]?.extra ?? const {}) == PostPlacement.story);
    // 1.4.1: an Instagram account posting Post + Story: the story can get the
    // caption on its photo too.
    final postAndStory = !widget.defaults &&
        networks.contains('instagram') &&
        accounts.any((a) =>
            a.platformId == 'instagram' &&
            composer.selected.contains(a.id) &&
            placementOfExtra(composer.overrides[a.id]?.extra ?? const {}) == PostPlacement.feedAndStory);

    Widget label(String text) => Padding(
          padding: const EdgeInsets.only(top: Space.lg, bottom: Space.sm),
          child: Text(text, style: context.text.titleSmall),
        );
    Widget swatches(int selected, ValueChanged<int> onPick, {required String what}) => CaptionSwatches(selected: selected, onPick: onPick, what: what);

    final preview = ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 340, maxWidth: 260),
      child: CaptionPhotoPreview(platformId: platform, photo: photo, text: _style.wordsFor(sample), style: _style, storyMode: storyMode),
    );

    final controls = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (final id in networks)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Write the caption on the ${registry.descriptor(id)?.name ?? id} photo', style: context.text.bodyMedium),
          value: captionOnPhotoFor(id, settings, composer.captionOnPhoto),
          onChanged: (on) => _setCaptionOn(id, on),
        ),
      if (postAndStory)
        SwitchListTile(
          key: const Key('caption-on-story'),
          contentPadding: EdgeInsets.zero,
          title: Text('Write it on the Instagram story too', style: context.text.bodyMedium),
          subtitle: Text('A story has no caption field: its photo gets your caption, in the story\'s 9:16 frame.', style: context.text.bodySmall),
          value: settings.captionOnStory,
          onChanged: captionOnPhotoFor('instagram', settings, composer.captionOnPhoto)
              ? (on) => ref.read(settingsProvider.notifier).update((x) => x.copyWith(captionOnStory: on))
              : null,
        ),
      if (!widget.defaults) ...[
        label('Words on the photo'),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: EmojiTargetField(
              controller: _words,
              onChanged: _wordsChanged,
              isDefault: true,
              child: TextField(
                contextMenuBuilder: nfEditMenu,
                key: const Key('caption-words'),
                controller: _words,
                minLines: 1,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: 'Same as the caption',
                  helperText: 'Leave empty to use your caption, without trailing hashtags and links.',
                  helperMaxLines: 2,
                  suffixIcon: _words.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Use the caption',
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _words.clear();
                            _apply(_style.copyWith(clearText: true));
                          },
                        ),
                ),
                onChanged: _wordsChanged,
              ),
            ),
          ),
          const SizedBox(width: Space.xs),
          const EmojiButton(),
        ]),
      ],
      label('Place'),
      Wrap(spacing: Space.xs, runSpacing: Space.xs, children: [
        for (final p in CaptionPlacement.values)
          Tooltip(
            message: p.description,
            child: ChoiceChip(
              key: Key('caption-placement-${p.name}'),
              label: Text(p.label),
              selected: _style.placement == p,
              onSelected: (_) => _apply(_style.copyWith(placement: p)),
            ),
          ),
      ]),
      label('Text size'),
      Row(children: [
        FilterChip(
          key: const Key('caption-size-automatic'),
          label: const Text('Fit automatically'),
          selected: !_style.fixedSize,
          onSelected: (on) => _apply(on ? _style.copyWith(automaticSize: true) : _style.copyWith(textScale: 1)),
        ),
        if (_style.fixedSize)
          Expanded(
            child: Slider(
              value: _style.textScale!,
              min: CaptionStyle.minTextScale,
              max: CaptionStyle.maxTextScale,
              divisions: 20,
              label: '${(_style.textScale! * 100).round()}%',
              onChanged: (v) => _apply(_style.copyWith(textScale: v)),
            ),
          ),
      ]),
      label('Text colour'),
      swatches(_style.textColor, (c) => _apply(_style.copyWith(textColor: c)), what: 'Text'),
      label('Background'),
      Wrap(spacing: Space.xs, runSpacing: Space.xs, children: [
        for (final b in CaptionBackground.values)
          ChoiceChip(
            key: Key('caption-background-${b.name}'),
            label: Text(b.label),
            selected: _style.background == b,
            onSelected: (_) => _apply(_style.copyWith(background: b)),
          ),
      ]),
      if (_style.background == CaptionBackground.solid) ...[
        const SizedBox(height: Space.sm),
        swatches(_style.backgroundColor, (c) => _apply(_style.copyWith(backgroundColor: c)), what: 'Background'),
      ],
      if (_style.background != CaptionBackground.none)
        _slider(context, 'Opacity', _style.opacity, 0, 1, '${(_style.opacity * 100).round()}%', (v) => _apply(_style.copyWith(opacity: v))),
      label('Alignment'),
      Wrap(spacing: Space.xs, runSpacing: Space.xs, children: [
        for (final a in TextCardAlignment.values)
          Tooltip(
            message: '${a.label}: ${a.description}',
            child: ChoiceChip(
              key: Key('caption-alignment-${a.name}'),
              // The check takes the icon's place while it is chosen.
              avatar: _style.alignment == a ? null : Icon(a.icon, size: 16),
              label: Text(a.label),
              selected: _style.alignment == a,
              onSelected: (_) => _apply(_style.copyWith(alignment: a)),
            ),
          ),
      ]),
      label('Font'),
      Wrap(spacing: Space.xs, runSpacing: Space.xs, children: [
        for (final f in TextCardFont.values)
          ChoiceChip(
            label: Text(f == TextCardFont.original ? 'Inter' : f.label),
            selected: _style.customFont == null && _style.font == f,
            onSelected: (_) => _apply(_style.copyWith(font: f, clearCustomFont: true)),
          ),
        // 1.3: cards. A font installed on this device or imported.
        if (_style.customFont case final custom?)
          ChoiceChip(
            key: const Key('caption-custom-font'),
            label: Text(custom.family),
            selected: true,
            onSelected: (_) => _pickFont(platform),
          ),
        ActionChip(
          key: const Key('caption-more-fonts'),
          avatar: const Icon(Icons.more_horiz_rounded, size: 16),
          label: const Text('More fonts…'),
          onPressed: () => _pickFont(platform),
        ),
      ]),
      if (_style.customFont case final custom?)
        if (ref.watch(captionFontReadyProvider(custom)) case AsyncData(value: false)) ...[
          Padding(
            padding: const EdgeInsets.only(top: Space.xs),
            child: Text(
              '${custom.family} is not on this device, so the caption uses ${_style.font == TextCardFont.original ? 'Inter' : _style.font.label} here.',
              style: context.text.bodySmall?.copyWith(color: nf.textFaint),
            ),
          ),
          MissingFontDownloadButton(font: custom),
        ],
      const SizedBox(height: Space.md),
      Wrap(spacing: Space.xs, runSpacing: Space.xs, children: [
        FilterChip(
          key: const Key('caption-bold'),
          avatar: _style.bold ? null : const Icon(Icons.format_bold_rounded, size: 16),
          label: const Text('Bold'),
          selected: _style.bold,
          onSelected: (v) => _apply(_style.copyWith(bold: v)),
        ),
        FilterChip(
          key: const Key('caption-shadow'),
          avatar: _style.shadow ? null : const Icon(Icons.blur_on_rounded, size: 16),
          label: const Text('Shadow'),
          selected: _style.shadow,
          onSelected: (v) => _apply(_style.copyWith(shadow: v)),
        ),
      ]),
      _slider(context, 'Line spacing', _style.lineSpacing, CaptionStyle.minLineSpacing, CaptionStyle.maxLineSpacing,
          _style.lineSpacing.toStringAsFixed(2), (v) => _apply(_style.copyWith(lineSpacing: v))),
      _slider(context, 'Padding', _style.padding, 0, CaptionStyle.maxPadding, '${_style.padding.round()} px',
          (v) => _apply(_style.copyWith(padding: v.roundToDouble()))),
    ]);

    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(Space.xxl, Space.xl, Space.lg, Space.sm),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.defaults ? 'Default caption style' : 'Caption on photo', style: context.text.headlineSmall),
          const SizedBox(height: 2),
          Text(
            widget.defaults
                ? 'How new posts write the caption on TikTok and Instagram photos. Each post can change it.'
                : 'Your caption, written on the first photo for TikTok and Instagram. It is still posted as text too.',
            style: context.text.bodySmall,
          ),
        ]),
      ),
      Flexible(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Space.xxl, Space.sm, Space.xxl, Space.lg),
          child: LayoutBuilder(
            builder: (context, c) => c.maxWidth >= 560
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    // Top-aligned in its column, so the preview keeps the
                    // network's shape (a stretched one lost TikTok's 9:16).
                    SizedBox(width: 220, child: Align(alignment: Alignment.topCenter, child: preview)),
                    const SizedBox(width: Space.xl),
                    Expanded(child: controls),
                  ])
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Center(child: preview), controls]),
          ),
        ),
      ),
      Divider(height: 1, color: nf.border),
      Padding(
        padding: const EdgeInsets.fromLTRB(Space.xxl, Space.md, Space.xxl, Space.lg),
        child: Wrap(alignment: WrapAlignment.end, spacing: Space.sm, runSpacing: Space.sm, children: [
          TextButton.icon(
            onPressed: () {
              final base = widget.defaults ? const CaptionStyle() : CaptionStyle.fromJson(settings.captionStyle);
              _words.clear();
              _apply(base);
            },
            icon: const Icon(Icons.restart_alt_rounded, size: 18),
            label: Text(widget.defaults ? 'Reset' : 'Use the default'),
            style: TextButton.styleFrom(foregroundColor: nf.textMuted),
          ),
          if (!widget.defaults)
            OutlinedButton(
              onPressed: () {
                ref.read(settingsProvider.notifier).update((x) => x.copyWith(captionStyle: _style.copyWith(clearText: true).toJson()));
                showToast(context, 'Saved as the default caption style', icon: Icons.check_rounded);
              },
              child: const Text('Save as default'),
            ),
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
        ]),
      ),
    ]);
  }

  Widget _slider(BuildContext context, String title, double value, double min, double max, String shown, ValueChanged<double> onChanged) => Padding(
        padding: const EdgeInsets.only(top: Space.sm),
        child: Row(children: [
          SizedBox(width: 96, child: Text(title, style: context.text.bodyMedium)),
          Expanded(child: Slider(value: value.clamp(min, max), min: min, max: max, label: shown, onChanged: onChanged)),
          SizedBox(width: 56, child: Text(shown, textAlign: TextAlign.end, style: context.text.bodySmall)),
        ]),
      );

}

/// The colours of [kCaptionColors] to choose from, and [selected] when it is
/// another one. [what] names the part they colour for screen readers; [onMore]
/// adds a last button for any other colour.
class CaptionSwatches extends StatelessWidget {
  const CaptionSwatches({super.key, required this.selected, required this.onPick, required this.what, this.onMore});

  final int selected;
  final ValueChanged<int> onPick;
  final String what;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return Wrap(spacing: Space.sm, runSpacing: Space.sm, children: [
      for (final c in [...kCaptionColors, if (onMore != null && !kCaptionColors.contains(selected)) selected])
        Semantics(
          button: true,
          selected: c == selected,
          label: '$what ${_colorName(c)}',
          child: InkWell(
            customBorder: Radii.circleBorder,
            onTap: () => onPick(c),
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: Color(c),
                shape: Radii.circleShape,
                border: Border.all(color: c == selected ? nf.accent : nf.borderStrong, width: c == selected ? 3 : 1),
              ),
              // 1.4.3: not by the ring alone.
              child: c == selected ? swatchCheck(Color(c)) : null,
            ),
          ),
        ),
      if (onMore != null)
        Tooltip(
          message: 'Another colour',
          child: Semantics(
            button: true,
            label: '$what another colour',
            child: InkWell(
              customBorder: Radii.circleBorder,
              onTap: onMore,
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(shape: Radii.circleShape, border: Border.all(color: nf.borderStrong)),
                child: Icon(Icons.add_rounded, size: 16, color: nf.textMuted),
              ),
            ),
          ),
        ),
    ]);
  }

  static String _colorName(int argb) => switch (argb) {
        0xFFFFFFFF => 'white',
        0xFF000000 => 'black',
        0xFFFFFF00 => 'yellow',
        0xFF7D00FF => 'purple',
        0xFFFF3B30 => 'red',
        0xFFFF9500 => 'orange',
        0xFF34C759 => 'green',
        0xFF0A84FF => 'blue',
        0xFFFF2D55 => 'pink',
        _ => '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}',
      };
}
