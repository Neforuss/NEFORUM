import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:neforum_core/neforum_core.dart' hide Visibility;

import '../../media/aligned_text.dart';
import '../../media/caption_fonts.dart';
import '../../media/caption_overlay.dart';
import '../../media/caption_style.dart';
import '../../media/emoji_text.dart';
import '../../media/photo_text.dart';
import '../../media/text_card.dart';
import '../../state/captioned_photos.dart';
import '../../state/composer.dart';
import '../../state/fitted_photos.dart';
import '../../state/providers.dart';
import '../../state/settings.dart';
import '../../theme/tokens.dart';
import '../../widgets/buttons.dart';
import '../../widgets/edit_menu.dart';
import '../../widgets/selection_marks.dart';
import 'caption_editor_sheet.dart' show CaptionSwatches;
import 'card_colour_dialog.dart';
import 'emoji_insert.dart';
import 'font_download_sheet.dart';
import 'font_picker_sheet.dart';
import 'photo_with_text.dart';

/// "Edit photos", right under the photos in the composer. Not there without a
/// photo to edit (only videos, sound or GIFs) or in an article.
class EditPhotosButton extends ConsumerWidget {
  const EditPhotosButton({super.key, this.part, this.padding = EdgeInsets.zero});

  /// The thread part whose photos it is under; null for the whole post's.
  /// The editor has every photo of the post either way, and opens on the
  /// first one here.
  final int? part;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(composerProvider);
    final photos = editablePhotos(part == null ? c.media : c.mediaOfPart(part!));
    if (photos.isEmpty || c.isArticle) return const SizedBox.shrink();
    return Padding(
      padding: padding,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: OutlinedButton.icon(
          key: Key('edit-photos${part == null ? '' : '-$part'}'),
          onPressed: () => showPhotoEditor(context, photoId: photos.first.id),
          icon: const Icon(Icons.photo_filter_rounded, size: 18),
          label: const Text('Edit photos'),
        ),
      ),
    );
  }
}

/// Opens the photo editor on [photoId] (the first photo by default), shown
/// first the way [platformId] gets it. Every change goes to the composer at
/// once; Undo takes them back one by one.
Future<void> showPhotoEditor(BuildContext context, {String? platformId, String? photoId}) {
  final editor = PhotoEditor(platformId: platformId, photoId: photoId);
  if (context.isCompact) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      // Over the app's navigation: the photo needs the room.
      useRootNavigator: true,
      // A drag moves the text on the photo.
      enableDrag: false,
      builder: (context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: FractionallySizedBox(heightFactor: 1, child: editor),
      ),
    );
  }
  return showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1080, maxHeight: 820), child: editor),
    ),
  );
}

/// A photo the way one or more networks get it.
class _Look {
  _Look(this.name, {required this.platformId, required this.file, this.original, this.on, this.blockFrame});

  /// The first network it is for, which also names it for [ValueKey]s.
  final String name;
  final List<String> others = [];
  final String platformId;
  final MediaAttachment file;
  final MediaAttachment? original;
  final WordsOnPhoto? on;
  final double? blockFrame;

  double get aspect => PhotoWithText.aspectOf(file, on, blockFrame) ?? 1;

  /// The words are in a block above the photo, not on it.
  bool get inBlock => on?.style.placement == CaptionPlacement.blockAbove && blockFrame != null;

  /// Words over the photo, which can be moved.
  bool get movable => on != null && on!.style.placement != CaptionPlacement.blockAbove;

  String get label => others.isEmpty ? name : (others.length == 1 ? '$name, ${others.single}' : '$name + ${others.length} more');

  bool looksLike(_Look o) =>
      (aspect - o.aspect).abs() < 0.005 &&
      on?.words == o.on?.words &&
      on?.style == o.on?.style &&
      inBlock == o.inBlock &&
      (on == null ||
          on!.style.font.resolve(platformId) == o.on!.style.font.resolve(o.platformId) &&
              captionSafeArea(platformId, aspect) == captionSafeArea(o.platformId, o.aspect));
}

/// A network of the post that gets photos, with the words on each.
class _Network {
  _Network(this.preview, this.isOn, this.words);
  final TargetPreview preview;
  final bool isOn;
  final Map<String, WordsOnPhoto> words;
  String get id => preview.descriptor.id;
  String get name => preview.descriptor.name;

  MediaAttachment? fileOf(MediaAttachment photo) => preview.variant.media.where((m) => (m.derivedFrom ?? m.id) == photo.id).firstOrNull;
}

/// What Undo goes back to.
typedef _Snapshot = ({Map<String, PhotoText?> texts, Map<String, bool> networks, List<String> remembered});

/// The photo editor (1.5): every photo of the post in a strip, the chosen one
/// large with its text as it is posted, and the controls beside it (below it
/// on a phone).
class PhotoEditor extends ConsumerStatefulWidget {
  const PhotoEditor({super.key, this.platformId, this.photoId});

  final String? platformId;
  final String? photoId;

  @override
  ConsumerState<PhotoEditor> createState() => _PhotoEditorState();
}

class _PhotoEditorState extends ConsumerState<PhotoEditor> {
  /// How close (as a share of the photo's height) the text stops at top,
  /// middle and bottom while it is dragged, and how far a key moves it.
  static const double _snap = 0.025, _step = 0.02;
  static const double _thumb = 56;

  final TextEditingController _words = TextEditingController();
  final FocusNode _photoFocus = FocusNode(debugLabel: 'photo');
  final ScrollController _strip = ScrollController();

  String? _photoId;

  /// The network's look chosen under the photo, by name; null: the first.
  String? _shown;

  final List<_Snapshot> _undo = [];

  /// What the last step changed: more of the same (typing, a slider) is one
  /// step.
  String? _lastEdit;

  /// The text while it is dragged, not in the composer yet.
  CaptionStyle? _moving;
  double _from = 0, _dragged = 0, _swiped = 0;

  /// The style was just copied to all photos.
  bool _applied = false;

  @override
  void initState() {
    super.initState();
    _photoId = widget.photoId;
    final photo = _photo();
    if (photo != null) _words.text = _fieldText(_textOf(photo));
  }

  @override
  void dispose() {
    _words.dispose();
    _photoFocus.dispose();
    _strip.dispose();
    super.dispose();
  }

  // -- The post ------------------------------------------------------------

  ComposerState get _composer => ref.read(composerProvider);
  AppSettings get _settings => ref.read(settingsProvider);
  bool get _edited => hasPhotoTexts(_composer.media);
  List<MediaAttachment> get _photos => editablePhotos(_composer.media);
  CaptionStyle get _defaultLook => captionStyleFor(_composer.captionStyle, _settings);
  Post get _post => _composer.toPost(id: 'preview', status: PostStatus.draft, now: DateTime.now());

  MediaAttachment? _photo() {
    final photos = _photos;
    return photos.where((m) => m.id == _photoId).firstOrNull ?? photos.firstOrNull;
  }

  bool _isOn(String platformId) => captionOnPhotoFor(platformId, _settings, _composer.captionOnPhoto, edited: _edited);

  /// The post's networks that get at least one of its photos, one of each.
  List<_Network> _networks() {
    final photos = {for (final m in _photos) m.id};
    final post = _post, look = _defaultLook;
    final seen = <String>{};
    return [
      for (final p in ref.read(composerPreviewsProvider))
        if (p.account.enabled && p.variant.media.any((m) => photos.contains(m.derivedFrom ?? m.id)) && seen.add(p.descriptor.id))
          _Network(p, _isOn(p.descriptor.id), wordsOnPhotos(post, p.target, p.descriptor, p.variant.media, look)),
    ];
  }

  /// The photos that carry the automatic caption now, before the first edit.
  Set<String> _captionedByItself(List<_Network> networks) {
    if (_edited) return const {};
    final out = <String>{};
    for (final n in networks) {
      if (!n.isOn) continue;
      final media = n.preview.variant.media;
      out.addAll([for (final m in media) if (n.words.containsKey(m.id)) m.derivedFrom ?? m.id]);
      // No caption written yet: it goes on the first photo once there is one.
      final first = media.firstOrNull;
      if (n.words.isEmpty && first != null && _photos.any((m) => m.id == (first.derivedFrom ?? first.id))) out.add(first.derivedFrom ?? first.id);
    }
    return out;
  }

  /// The text on [photo] as it is: its own, or the automatic caption.
  PhotoText _textOf(MediaAttachment photo) {
    final own = photoTextOf(photo);
    if (own != null) return own;
    final look = _defaultLook;
    final style = look.copyWith(clearText: true);
    if (!_captionedByItself(_networks()).contains(photo.id)) return PhotoText(style: style);
    return PhotoText(style: style, caption: look.text == null, words: look.text ?? '');
  }

  String _fieldText(PhotoText text) => text.caption ? '' : text.words;

  // -- Changes -------------------------------------------------------------

  _Snapshot _snapshot([Map<String, bool> now = const {}]) => (
        texts: {for (final m in _photos) m.id: photoTextOf(m)},
        networks: {..._composer.captionOnPhoto, ...now},
        remembered: _settings.captionPhotoPlatforms,
      );

  void _remember(String what, _Snapshot before) {
    if (_lastEdit != what) _undo.add(before);
    _lastEdit = what;
  }

  /// Puts [change] on the photos. From the first change on, every photo has
  /// its own text: what the automatic caption put on them is kept as theirs.
  /// [keepNetworks]: Instagram and TikTok stay on or off as they are.
  void _edit(String what, Map<String, PhotoText> change, {bool keepNetworks = false}) {
    final networks = _networks();
    final first = !_edited;
    final before = {for (final m in _photos) m.id: _textOf(m)};
    final after = {...before, ...change};
    final choices = {..._composer.captionOnPhoto};
    final automatic = _captionedByItself(networks);
    // A network the automatic caption was off for stays off.
    if (first && (keepNetworks || automatic.isNotEmpty)) {
      for (final n in networks) {
        if (kCaptionPhotoPlatforms.contains(n.id)) choices[n.id] = n.isOn;
      }
    }
    bool on(String id) => captionOnPhotoFor(id, _settings, choices, edited: true);
    // The first words on a photo have to go somewhere: Instagram and TikTok
    // where they are in the post, else every network that gets the photos.
    if (!before.values.any((t) => t.hasWords) && after.values.any((t) => t.hasWords) && !networks.any((n) => on(n.id))) {
      final usual = networks.where((n) => kCaptionPhotoPlatforms.contains(n.id));
      for (final n in usual.isEmpty ? networks : usual) {
        choices[n.id] = true;
      }
    }
    _applied = false;
    _remember(what, _snapshot());
    ref.read(composerProvider.notifier).setPhotoTexts(first ? after : change, networks: choices);
    setState(() {});
  }

  void _style(String what, CaptionStyle Function(CaptionStyle s) change) {
    final photo = _photo();
    if (photo == null) return;
    final text = _textOf(photo);
    _edit('$what:${photo.id}', {photo.id: text.copyWith(style: change(text.style))});
  }

  void _wordsChanged(String value) {
    final photo = _photo();
    if (photo == null) return;
    final text = _textOf(photo);
    if (_fieldText(text) == value) return;
    _edit('words:${photo.id}', {photo.id: text.copyWith(words: value, caption: false)});
    // One step for each word typed.
    if (value.isNotEmpty && value.trimRight() != value) _lastEdit = null;
  }

  void _useCaption(bool on) {
    final photo = _photo();
    if (photo == null) return;
    final text = _textOf(photo).copyWith(caption: on);
    _edit('caption:${photo.id}', {photo.id: text});
    _lastEdit = null;
    _words.text = _fieldText(text);
  }

  void _applyToAll() {
    final photo = _photo();
    if (photo == null) return;
    final style = _textOf(photo).style;
    _edit('all', {for (final m in _photos) m.id: _textOf(m).copyWith(style: style)});
    _lastEdit = null;
    setState(() => _applied = true);
  }

  void _setNetwork(_Network n, bool on) {
    final edited = _edited;
    final automatic = kCaptionPhotoPlatforms.contains(n.id);
    // The setting may change below, so the state now is written down.
    final before = _snapshot({if (automatic) n.id: n.isOn});
    if (!edited && !automatic) {
      // Only text of the photos' own goes on this network.
      _edit('network', const {}, keepNetworks: true);
      _undo.removeLast();
    }
    _lastEdit = null;
    _remember('network', before);
    _lastEdit = null;
    ref.read(composerProvider.notifier).setCaptionOnPhoto(n.id, on);
    // The automatic caption's switch is remembered for the network.
    if (!edited && automatic) {
      ref.read(settingsProvider.notifier).update((x) => x.copyWith(
            captionPhotoPlatforms: on ? {...x.captionPhotoPlatforms, n.id}.toList() : x.captionPhotoPlatforms.where((p) => p != n.id).toList(),
          ));
    }
    setState(() {});
  }

  void _undoLast() {
    if (_undo.isEmpty) return;
    final last = _undo.removeLast();
    _lastEdit = null;
    _applied = false;
    ref.read(composerProvider.notifier).setPhotoTexts(last.texts, networks: last.networks);
    if (!listEquals(last.remembered, _settings.captionPhotoPlatforms)) {
      ref.read(settingsProvider.notifier).update((x) => x.copyWith(captionPhotoPlatforms: last.remembered));
    }
    final photo = _photo();
    setState(() {
      _moving = null;
      if (photo != null) _words.text = _fieldText(_textOf(photo));
    });
  }

  void _go(String photoId) {
    final photos = _photos;
    final index = photos.indexWhere((m) => m.id == photoId);
    if (index < 0 || photoId == _photo()?.id) return;
    setState(() {
      _photoId = photoId;
      _applied = false;
      _moving = null;
      _lastEdit = null;
      _words.text = _fieldText(_textOf(photos[index]));
    });
    if (_strip.hasClients) {
      final p = _strip.position;
      final to = (index * (_thumb + Space.sm) - (p.viewportDimension - _thumb) / 2).clamp(0.0, p.maxScrollExtent);
      final time = context.motion(Motion.medium);
      time == Duration.zero ? _strip.jumpTo(to) : _strip.animateTo(to, duration: time, curve: Motion.standard);
    }
  }

  void _goBy(int step) {
    final photos = _photos;
    final at = photos.indexWhere((m) => m.id == _photo()?.id) + step;
    if (at >= 0 && at < photos.length) _go(photos[at].id);
  }

  // -- Moving the text -----------------------------------------------------

  CaptionOverlayLayout _layoutOf(_Look look, CaptionStyle style) => CaptionOverlayLayout.measure(
        words: EmojiSupport.withoutMissing(look.on!.words).trim(),
        style: style,
        font: style.font.resolve(look.platformId),
        size: Size(1080, 1080 / look.aspect),
        safe: captionSafeArea(look.platformId, look.aspect),
      );

  double _middleOf(_Look look) {
    final l = _layoutOf(look, look.on!.style);
    final at = l.box.center.dy / (1080 / look.aspect);
    l.dispose();
    return at;
  }

  /// The style with the text's middle at [to]; within [snap] of top, middle or
  /// bottom it goes there, which each network keeps clear of its buttons.
  CaptionStyle _movedTo(_Look look, double to, double snap) {
    final style = look.on!.style;
    final l = _layoutOf(look, style);
    final at = to.clamp(l.lowest, l.highest).toDouble();
    final near = l.stops.entries.reduce((a, b) => (a.value - at).abs() <= (b.value - at).abs() ? a : b);
    l.dispose();
    return (near.value - at).abs() <= snap ? style.copyWith(placement: near.key, clearPosition: true) : style.copyWith(position: at);
  }

  void _dragBy(_Look look, double dy, double height) {
    _dragged += dy;
    final next = _movedTo(look, _from + _dragged / height, _snap);
    // A tick as it settles at top, middle or bottom.
    if (next.position == null && _moving?.position != null) HapticFeedback.selectionClick();
    setState(() => _moving = next);
  }

  void _endDrag() {
    final style = _moving;
    if (style == null) return;
    _moving = null;
    _style('move', (_) => style);
    _lastEdit = null;
  }

  void _nudge(_Look shown, double by) {
    final photo = _photo();
    if (photo == null || !shown.movable) return;
    // From where the text is now: keys can come faster than frames.
    final look = _withStyle(shown, _textOf(photo).style);
    final style = _movedTo(look, _middleOf(look) + by, _step * 0.45);
    if (style != look.on!.style) _style('nudge', (_) => style);
  }

  KeyEventResult _onKey(KeyEvent event, _Look? look) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    // In the text field the keys are the field's.
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused == null || focused.widget is EditableText || focused.findAncestorWidgetOfExactType<EditableText>() != null) return KeyEventResult.ignored;
    final keys = HardwareKeyboard.instance;
    if (event.logicalKey == LogicalKeyboardKey.keyZ && (keys.isControlPressed || keys.isMetaPressed) && !keys.isShiftPressed) {
      _undoLast();
      return KeyEventResult.handled;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowLeft:
        _goBy(-1);
      case LogicalKeyboardKey.arrowRight:
        _goBy(1);
      case LogicalKeyboardKey.arrowUp when _photoFocus.hasPrimaryFocus && look != null:
        _nudge(look, -_step);
      case LogicalKeyboardKey.arrowDown when _photoFocus.hasPrimaryFocus && look != null:
        _nudge(look, _step);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // -- What it shows -------------------------------------------------------

  /// The different ways the networks that get the text get [photo]; the
  /// photo as it is when there is none.
  List<_Look> _looksOf(MediaAttachment photo, List<_Network> networks) {
    final looks = <_Look>[];
    void add(_Look look) {
      final same = looks.where((l) => l.looksLike(look)).firstOrNull;
      same == null ? looks.add(look) : same.others.add(look.name);
    }

    final registry = ref.read(registryProvider);
    for (final n in networks.where((n) => n.isOn)) {
      final file = n.fileOf(photo);
      if (file == null) continue;
      final v = n.preview.variant;
      final on = n.words[file.id];
      add(_Look(n.name, platformId: n.id, file: file, original: file.derivedFrom == null ? null : photo, on: on, blockFrame: fullFrameAspect(n.id, v)));
      if (n.id == 'instagram' && v.placement == PostPlacement.feedAndStory && _settings.captionOnStory) {
        final adapter = registry.byId(n.id);
        final fit = adapter == null || _settings.photoFit == PhotoFitMode.off ? null : effectivePhotoFit(adapter, n.preview.account, v.asStory(), _settings);
        final fitted = fit != null && fit.problemsOf(photo).isNotEmpty;
        add(_Look('${n.name} story',
            platformId: n.id, file: fitted ? fit.standIn(photo, _settings.photoFit) : photo, original: fitted ? photo : null, on: on, blockFrame: 9 / 16));
      }
    }
    if (looks.isNotEmpty) return looks;
    final text = _textOf(photo);
    final words = (text.caption ? captionWords(_post, PostTarget(accountId: '')) : text.words).trim();
    return [_Look('', platformId: '', file: photo, on: words.isEmpty ? null : (style: text.style, words: words, own: true))];
  }

  _Look _withStyle(_Look look, CaptionStyle style) => _Look(look.name,
        platformId: look.platformId,
        file: look.file,
        original: look.original,
        blockFrame: look.blockFrame,
        on: (style: style, words: look.on!.words, own: look.on!.own));

  @override
  Widget build(BuildContext context) {
    ref.watch(composerProvider);
    ref.watch(settingsProvider);
    ref.watch(composerPreviewsProvider);
    final photos = _photos;
    final photo = _photo();
    if (photo == null) return const SizedBox.shrink();
    final networks = _networks();
    final looks = _looksOf(photo, networks);
    final platform = networks.where((n) => n.id == widget.platformId).firstOrNull?.name;
    bool named(_Look l, String? name) => name != null && (l.name == name || l.others.contains(name));
    final look = looks.where((l) => named(l, _shown)).firstOrNull ?? looks.where((l) => named(l, platform)).firstOrNull ?? looks.first;
    final index = photos.indexOf(photo);

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(Space.lg, Space.md, Space.md, Space.sm),
      child: Row(children: [
        Expanded(
          child: Row(children: [
            Flexible(child: Text('Edit photos', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleLarge)),
            if (photos.length > 1) ...[
              const SizedBox(width: Space.sm),
              Text('${index + 1} of ${photos.length}', key: const Key('photo-count'), style: context.text.bodySmall),
            ],
          ]),
        ),
        ToolButton(key: const Key('photo-undo'), icon: Icons.undo_rounded, tooltip: 'Undo', onPressed: _undo.isEmpty ? null : _undoLast),
        const SizedBox(width: Space.sm),
        FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
      ]),
    );
    final stage = _stage(context, photos, index, look);
    final views = looks.length < 2 ? null : _views(looks, look);
    final strip = photos.length < 2 ? null : _photoStrip(photos, photo, networks);

    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (_, e) => _onKey(e, look),
      child: Material(
        type: MaterialType.transparency,
        child: LayoutBuilder(builder: (context, c) {
          if (c.maxWidth >= 640) {
            return Column(children: [
              header,
              Divider(height: 1, color: context.nf.border),
              Expanded(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(
                    child: ColoredBox(
                      color: context.nf.surfaceSunken,
                      child: Column(children: [
                        Expanded(child: Padding(padding: const EdgeInsets.all(Space.md), child: stage)),
                        ?views,
                        if (strip != null) Padding(padding: const EdgeInsets.only(bottom: Space.md), child: strip),
                      ]),
                    ),
                  ),
                  VerticalDivider(width: 1, color: context.nf.border),
                  SizedBox(
                    width: c.maxWidth >= 900 ? 380 : 320,
                    child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(Space.lg, 0, Space.lg, Space.xl), child: _controls(context, photo, photos, networks)),
                  ),
                ]),
              ),
            ]);
          }
          // The keyboard takes half of a phone: the photo stays, smaller, and
          // the strip waits.
          final tight = c.maxHeight < 440;
          return Column(children: [
            header,
            SizedBox(
              height: math.max(120.0, c.maxHeight * (tight ? 0.36 : 0.4)),
              child: ColoredBox(color: context.nf.surfaceSunken, child: Padding(padding: const EdgeInsets.symmetric(vertical: Space.sm), child: stage)),
            ),
            if (!tight && views != null) ColoredBox(color: context.nf.surfaceSunken, child: views),
            if (!tight && strip != null)
              Container(width: double.infinity, color: context.nf.surfaceSunken, padding: const EdgeInsets.only(bottom: Space.sm), child: strip),
            Divider(height: 1, color: context.nf.border),
            Expanded(
              child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(Space.lg, 0, Space.lg, Space.xl), child: _controls(context, photo, photos, networks)),
            ),
          ]);
        }),
      ),
    );
  }

  Widget _stage(BuildContext context, List<MediaAttachment> photos, int index, _Look look) {
    final nf = context.nf;
    final moving = _moving;
    final shown = moving == null || look.on == null ? look : _withStyle(look, moving);
    final on = shown.on;
    final at = look.movable ? (_middleOf(look) * 100).round() : null;
    final picture = LayoutBuilder(builder: (context, c) {
      final height = math.min(c.maxHeight, c.maxWidth / shown.aspect);
      return Center(
        child: SizedBox(
          width: height * shown.aspect,
          height: height,
          child: Focus(
            focusNode: _photoFocus,
            autofocus: true,
            child: Semantics(
              image: true,
              label: 'Photo ${index + 1} of ${photos.length}${on == null ? '' : ', text: ${on.words}'}',
              value: at == null ? null : 'Text at $at% of the height',
              increasedValue: at == null ? null : 'Lower',
              decreasedValue: at == null ? null : 'Higher',
              onIncrease: at == null ? null : () => _nudge(look, _step),
              onDecrease: at == null ? null : () => _nudge(look, -_step),
              child: MouseRegion(
                cursor: look.movable ? SystemMouseCursors.resizeUpDown : MouseCursor.defer,
                child: GestureDetector(
                  key: const Key('photo-stage'),
                  behavior: HitTestBehavior.opaque,
                  dragStartBehavior: DragStartBehavior.down,
                  onTap: _photoFocus.requestFocus,
                  onVerticalDragStart: look.movable
                      ? (_) {
                          _photoFocus.requestFocus();
                          _from = _middleOf(look);
                          _dragged = 0;
                        }
                      : null,
                  onVerticalDragUpdate: look.movable ? (d) => _dragBy(look, d.delta.dy, height) : null,
                  onVerticalDragEnd: look.movable ? (_) => _endDrag() : null,
                  onVerticalDragCancel: look.movable ? () => setState(() => _moving = null) : null,
                  onHorizontalDragStart: (_) => _swiped = 0,
                  onHorizontalDragUpdate: (d) => _swiped += d.delta.dx,
                  onHorizontalDragEnd: (d) {
                    final speed = d.primaryVelocity ?? 0;
                    if (_swiped.abs() > 60 || (speed.abs() > 300 && speed.sign == _swiped.sign)) _goBy(_swiped < 0 ? 1 : -1);
                  },
                  child: ListenableBuilder(
                    listenable: Listenable.merge([_photoFocus, FocusManager.instance]),
                    builder: (context, child) => DecoratedBox(
                      position: DecorationPosition.foreground,
                      decoration: BoxDecoration(
                        border: _photoFocus.hasPrimaryFocus && FocusManager.instance.highlightMode == FocusHighlightMode.traditional
                            ? Border.all(color: nf.accent, width: 2)
                            : null,
                      ),
                      child: child,
                    ),
                    child: ClipRect(
                      child: PhotoWithText(
                        key: const Key('photo-large'),
                        platformId: shown.platformId,
                        file: shown.file,
                        original: shown.original,
                        on: on,
                        blockFrame: shown.blockFrame,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    });
    if (photos.length < 2) return Padding(padding: const EdgeInsets.symmetric(horizontal: Space.sm), child: picture);
    return Row(children: [
      ToolButton(
          key: const Key('photo-previous'), icon: Icons.chevron_left_rounded, size: 44, tooltip: 'Previous photo', onPressed: index == 0 ? null : () => _goBy(-1)),
      Expanded(child: picture),
      ToolButton(
          key: const Key('photo-next'),
          icon: Icons.chevron_right_rounded,
          size: 44,
          tooltip: 'Next photo',
          onPressed: index == photos.length - 1 ? null : () => _goBy(1)),
    ]);
  }

  /// "See it on": the shapes and fonts the networks get the photo in.
  Widget _views(List<_Look> looks, _Look current) => SizedBox(
        height: 44,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: Space.lg, vertical: Space.xs),
          children: [
            Center(child: Text('See it on', style: context.text.bodySmall)),
            const SizedBox(width: Space.sm),
            for (final l in looks)
              Padding(
                padding: const EdgeInsets.only(right: Space.xs),
                child: ChoiceChip(
                  key: Key('photo-view-${l.name}'),
                  label: Text(l.label),
                  tooltip: 'See it on ${l.label}',
                  selected: identical(l, current),
                  onSelected: (_) => setState(() => _shown = l.name),
                ),
              ),
          ],
        ),
      );

  Widget _photoStrip(List<MediaAttachment> photos, MediaAttachment current, List<_Network> networks) => SizedBox(
        height: _thumb,
        child: ListView.separated(
          controller: _strip,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: Space.lg),
          itemCount: photos.length,
          separatorBuilder: (_, _) => const SizedBox(width: Space.sm),
          itemBuilder: (context, i) {
            final m = photos[i];
            final selected = m.id == current.id;
            final look = _looksOf(m, networks).first;
            return Semantics(
              button: true,
              selected: selected,
              label: 'Photo ${i + 1}',
              child: InkWell(
                key: Key('photo-thumb-${m.id}'),
                borderRadius: Radii.rXs,
                onTap: () => _go(m.id),
                child: Container(
                  width: _thumb,
                  height: _thumb,
                  foregroundDecoration: BoxDecoration(
                    borderRadius: Radii.rXs,
                    border: Border.all(color: selected ? context.nf.accent : context.nf.border, width: selected ? 2 : 1),
                  ),
                  child: ExcludeSemantics(
                    child: SelectionBadged(
                      selected: selected,
                      size: 16,
                      inset: 3,
                      child: ClipRRect(
                        borderRadius: Radii.rXs,
                        child: PhotoInFrame(platformId: look.platformId, file: look.file, original: look.original, on: look.on, blockFrame: look.blockFrame),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      );

  Widget _controls(BuildContext context, MediaAttachment photo, List<MediaAttachment> photos, List<_Network> networks) {
    final nf = context.nf;
    final text = _textOf(photo);
    final s = text.style;
    final block = s.placement == CaptionPlacement.blockAbove;
    final framed = networks.any((n) => kCaptionPhotoPlatforms.contains(n.id));
    final instagram = networks.where((n) => n.id == 'instagram').firstOrNull;
    final story = instagram != null && instagram.preview.variant.placement == PostPlacement.feedAndStory;
    final caption = captionWords(_post, PostTarget(accountId: ''));
    final platformId = networks.where((n) => n.isOn).firstOrNull?.id ?? '';

    Widget label(String text) => Padding(
          padding: const EdgeInsets.only(top: Space.lg, bottom: Space.sm),
          child: Text(text, style: context.text.titleSmall),
        );
    Widget wrap(List<Widget> children) => Wrap(spacing: Space.xs, runSpacing: Space.xs, children: children);
    Widget slider(String key, String title, double value, double min, double max, String shown, CaptionStyle Function(CaptionStyle s, double v) change) =>
        Row(children: [
          SizedBox(width: 84, child: Text(title, style: context.text.bodyMedium)),
          Expanded(
            child: Slider(
              key: Key('photo-$key'),
              value: value.clamp(min, max),
              min: min,
              max: max,
              label: shown,
              semanticFormatterCallback: (_) => '$title $shown',
              onChanged: (v) => _style(key, (s) => change(s, v)),
              onChangeEnd: (_) => _lastEdit = null,
            ),
          ),
          SizedBox(width: 48, child: Text(shown, textAlign: TextAlign.end, style: context.text.bodySmall)),
        ]);
    // Words that were white on dark would vanish on a light label, and back.
    CaptionStyle behind(CaptionStyle s, CaptionBackground b) {
      final light = b == CaptionBackground.translucentLight;
      final color = light && s.textColor == 0xFFFFFFFF ? 0xFF000000 : (!light && b != CaptionBackground.solid && s.textColor == 0xFF000000 ? 0xFFFFFFFF : null);
      return s.copyWith(bar: false, background: b, textColor: color);
    }

    Future<void> otherColour(String title, int current, CaptionStyle Function(CaptionStyle s, int colour) change, int usual, String usualLabel) async {
      final choice = await showCardColourDialog(context, title: title, current: current, fallback: Color(usual), defaultLabel: usualLabel);
      if (choice != null && mounted) _style('colour-$title', (s) => change(s, choice.color ?? usual));
      _lastEdit = null;
    }

    Future<void> pickFont() async {
      final next = await showFontPickerSheet(context, style: s, platformId: platformId);
      if (next == null || !mounted) return;
      _style('font', (s) => next.customFont == null ? s.copyWith(font: next.font, clearCustomFont: true) : s.copyWith(customFont: next.customFont));
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      label('Text on this photo'),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: EmojiTargetField(
            controller: _words,
            onChanged: _wordsChanged,
            isDefault: true,
            child: TextField(
              contextMenuBuilder: nfEditMenu,
              key: const Key('photo-text'),
              controller: _words,
              minLines: 1,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: text.caption ? (caption.isEmpty ? 'Your post\'s caption' : caption) : 'Write on the photo',
                hintMaxLines: 2,
              ),
              onChanged: _wordsChanged,
            ),
          ),
        ),
        const SizedBox(width: Space.xs),
        const EmojiButton(),
      ]),
      const SizedBox(height: Space.sm),
      wrap([
        FilterChip(key: const Key('photo-use-caption'), label: const Text('Use the post\'s caption'), selected: text.caption, onSelected: _useCaption),
      ]),
      if (networks.isNotEmpty) ...[
        label('Goes on'),
        wrap([
          for (final n in networks) FilterChip(key: Key('photo-on-${n.id}'), label: Text(n.name), selected: n.isOn, onSelected: (on) => _setNetwork(n, on)),
          if (story)
            FilterChip(
              key: const Key('photo-on-story'),
              label: const Text('Instagram story'),
              selected: instagram.isOn && _settings.captionOnStory,
              onSelected: instagram.isOn ? (on) => ref.read(settingsProvider.notifier).update((x) => x.copyWith(captionOnStory: on)) : null,
            ),
        ]),
        if (_edited && text.hasWords && !networks.any((n) => n.isOn))
          Padding(
            padding: const EdgeInsets.only(top: Space.sm),
            child: Text('Turn a network on, or the text is not posted.', style: context.text.bodySmall?.copyWith(color: nf.danger)),
          ),
      ],
      label('Behind the text'),
      wrap([
        ChoiceChip(
          key: const Key('photo-behind-bar'),
          label: const Text('Black bar'),
          selected: s.bar && !block,
          onSelected: (_) => _style(
              'behind',
              (s) => s.copyWith(
                    bar: true,
                    textColor: 0xFFFFFFFF,
                    alignment: TextCardAlignment.center,
                    placement: block ? CaptionPlacement.bottom : null,
                  )),
        ),
        for (final (b, name) in const [
          (CaptionBackground.translucentDark, 'Dark label'),
          (CaptionBackground.translucentLight, 'Light label'),
          (CaptionBackground.solid, 'Colour label'),
          (CaptionBackground.none, 'None'),
        ])
          ChoiceChip(
            key: Key('photo-behind-${b.name}'),
            label: Text(name),
            selected: (!s.bar || block) && s.background == b,
            onSelected: (_) => _style('behind', (s) => behind(s, b)),
          ),
      ]),
      if ((!s.bar || block) && s.background == CaptionBackground.solid) ...[
        const SizedBox(height: Space.sm),
        CaptionSwatches(
          what: 'Label',
          selected: s.backgroundColor,
          onPick: (c) => _style('label-colour', (s) => s.copyWith(backgroundColor: c)),
          onMore: () => otherColour('Label colour', s.backgroundColor, (s, c) => s.copyWith(backgroundColor: c), 0xFF000000, 'Black'),
        ),
      ],
      if ((!s.bar || block) && s.background != CaptionBackground.none)
        slider('opacity', 'Strength', s.opacity, 0, 1, '${(s.opacity * 100).round()}%', (s, v) => s.copyWith(opacity: v)),
      label('Place'),
      wrap([
        for (final p in const [CaptionPlacement.top, CaptionPlacement.middle, CaptionPlacement.bottom])
          ChoiceChip(
            key: Key('photo-place-${p.name}'),
            label: Text(p.label),
            selected: s.placement == p && s.position == null,
            onSelected: (_) => _style('place', (s) => s.copyWith(placement: p, clearPosition: true)),
          ),
        if (framed || block)
          ChoiceChip(
            key: const Key('photo-place-blockAbove'),
            label: const Text('Above the photo'),
            selected: block,
            onSelected: (_) => _style('place', (s) => s.copyWith(placement: CaptionPlacement.blockAbove, clearPosition: true, bar: false)),
          ),
      ]),
      if (!block)
        Padding(
          padding: const EdgeInsets.only(top: Space.xs),
          child: Text(
            context.isCompact ? 'Or drag the text up or down on the photo.' : 'Or drag the text on the photo, or press the up and down keys.',
            style: context.text.bodySmall,
          ),
        ),
      Padding(
        padding: const EdgeInsets.only(top: Space.md),
        child: SwitchListTile(
          key: const Key('photo-outline'),
          contentPadding: EdgeInsets.zero,
          title: Text('Outline', style: context.text.titleSmall),
          value: s.outlineWidth > 0,
          onChanged: (on) => _style(
              'outline',
              (s) => s.copyWith(
                    outlineWidth: on ? 6 : 0,
                    // An outline in the colour of the letters only fattens them.
                    outlineColor: on && s.outlineColor == s.textColor ? (s.textColor == 0xFF000000 ? 0xFFFFFFFF : 0xFF000000) : null,
                  )),
        ),
      ),
      if (s.outlineWidth > 0) ...[
        CaptionSwatches(
          what: 'Outline',
          selected: s.outlineColor,
          onPick: (c) => _style('outline-colour', (s) => s.copyWith(outlineColor: c)),
          onMore: () => otherColour('Outline colour', s.outlineColor, (s, c) => s.copyWith(outlineColor: c), 0xFF000000, 'Black'),
        ),
        slider('outline-width', 'Width', s.outlineWidth, CaptionStyle.minOutlineWidth, CaptionStyle.maxOutlineWidth, '${s.outlineWidth.round()}',
            (s, v) => s.copyWith(outlineWidth: v.roundToDouble())),
      ],
      label('Colour'),
      CaptionSwatches(
        what: 'Text',
        selected: s.textColor,
        onPick: (c) => _style('text-colour', (s) => s.copyWith(textColor: c)),
        onMore: () => otherColour('Text colour', s.textColor, (s, c) => s.copyWith(textColor: c), 0xFFFFFFFF, 'White'),
      ),
      label('Size'),
      wrap([
        FilterChip(
          key: const Key('photo-size-auto'),
          label: const Text('Fit automatically'),
          selected: !s.fixedSize,
          onSelected: (on) => _style('size-auto', (s) => on ? s.copyWith(automaticSize: true) : s.copyWith(textScale: 1)),
        ),
      ]),
      slider('size', 'Text', s.textScale ?? 1, CaptionStyle.minTextScale, CaptionStyle.maxTextScale,
          s.fixedSize ? '${(s.textScale! * 100).round()}%' : 'Auto', (s, v) => s.copyWith(textScale: (v * 20).round() / 20)),
      label('Font'),
      wrap([
        for (final f in TextCardFont.values)
          ChoiceChip(
            label: Text(f == TextCardFont.original ? 'Inter' : f.label),
            selected: s.customFont == null && s.font == f,
            onSelected: (_) => _style('font', (s) => s.copyWith(font: f, clearCustomFont: true)),
          ),
        if (s.customFont case final custom?) ChoiceChip(key: const Key('photo-custom-font'), label: Text(custom.family), selected: true, onSelected: (_) => pickFont()),
        ActionChip(
          key: const Key('photo-more-fonts'),
          avatar: const Icon(Icons.more_horiz_rounded, size: 16),
          label: const Text('More fonts…'),
          onPressed: pickFont,
        ),
      ]),
      if (s.customFont case final custom?)
        if (ref.watch(captionFontReadyProvider(custom)) case AsyncData(value: false)) ...[
          Padding(
            padding: const EdgeInsets.only(top: Space.xs),
            child: Text(
              '${custom.family} is not on this device, so ${s.font == TextCardFont.original ? 'Inter' : s.font.label} is used here.',
              style: context.text.bodySmall?.copyWith(color: nf.textFaint),
            ),
          ),
          MissingFontDownloadButton(font: custom),
        ],
      const SizedBox(height: Space.sm),
      wrap([
        FilterChip(
          key: const Key('photo-bold'),
          avatar: s.bold ? null : const Icon(Icons.format_bold_rounded, size: 16),
          label: const Text('Bold'),
          selected: s.bold,
          onSelected: (v) => _style('bold', (s) => s.copyWith(bold: v)),
        ),
        FilterChip(
          key: const Key('photo-shadow'),
          avatar: s.shadow ? null : const Icon(Icons.blur_on_rounded, size: 16),
          label: const Text('Shadow'),
          selected: s.shadow,
          onSelected: (v) => _style('shadow', (s) => s.copyWith(shadow: v)),
        ),
      ]),
      // The bar's words are always centred.
      if (!s.bar || block) ...[
        label('Alignment'),
        wrap([
          for (final a in TextCardAlignment.values)
            ChoiceChip(
              key: Key('photo-align-${a.name}'),
              avatar: s.alignment == a ? null : Icon(a.icon, size: 16),
              label: Text(a.label),
              tooltip: a.description,
              selected: s.alignment == a,
              onSelected: (_) => _style('align', (s) => s.copyWith(alignment: a)),
            ),
        ]),
      ],
      label('Spacing'),
      slider('line-spacing', 'Lines', s.lineSpacing, CaptionStyle.minLineSpacing, CaptionStyle.maxLineSpacing, s.lineSpacing.toStringAsFixed(2),
          (s, v) => s.copyWith(lineSpacing: v)),
      slider('padding', 'Around', s.padding, 0, CaptionStyle.maxPadding, '${s.padding.round()}', (s, v) => s.copyWith(padding: v.roundToDouble())),
      if (photos.length > 1) ...[
        const SizedBox(height: Space.lg),
        OutlinedButton.icon(
          key: const Key('photo-apply-all'),
          onPressed: _applyToAll,
          icon: Icon(_applied ? Icons.check_rounded : Icons.copy_all_rounded, size: 18),
          label: Text(_applied ? 'Applied to all photos' : 'Apply to all photos'),
        ),
        const SizedBox(height: Space.xs),
        Text('Copies the style, not the words.', textAlign: TextAlign.center, style: context.text.bodySmall),
      ],
    ]);
  }
}
