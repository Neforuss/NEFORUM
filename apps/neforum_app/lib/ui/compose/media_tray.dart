
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:neforum_core/neforum_core.dart' hide Visibility;

import '../../platform/clipboard_media.dart';
import '../../platform/env.dart';
import '../../platform/media_library.dart';
import '../../state/composer.dart';
import '../../state/providers.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/edit_menu.dart';
import '../../widgets/layout.dart';
import '../../widgets/media_thumb.dart';
import '../../widgets/surfaces.dart';
import 'emoji_insert.dart';
import 'paragraph_media_sheet.dart';
import 'track_details_sheet.dart';

/// What a picker gave: the files it attached to the library, and the names of
/// those it could not.
typedef MediaPick = ({List<MediaAttachment> added, List<String> rejected});

/// The picker behind every "Add media" control of the composer: the
/// platform's own ([pickMediaFromPlatform]). Null when the person backs out;
/// throws when the picker cannot open. Tests put a stand-in here.
final mediaPickerProvider = Provider<Future<MediaPick?> Function(BuildContext context)>(
  (ref) => (context) => pickMediaFromPlatform(context, ref.read(servicesProvider).media),
);

/// Opens the platform picker and imports the chosen photos, videos or sound
/// files into [library]. Phones ask first: their photo picker shows no sound
/// files. Null when the person backs out of that question.
Future<MediaPick?> pickMediaFromPlatform(BuildContext context, MediaLibrary library) async {
  final added = <MediaAttachment>[];
  final rejected = <String>[];
  var sound = false;
  if (Env.isMobile) {
    final choice = await _askPhoneSource(context);
    if (choice == null || !context.mounted) return null;
    if (choice == _PhoneSource.paste) {
      final pasted = await ClipboardMedia.readImage();
      if (pasted == null) {
        if (context.mounted) _noPhotoToPaste(context);
        return null;
      }
      return _importPasted(pasted, library);
    }
    sound = choice == _PhoneSource.sound;
  }
  if (Env.isMobile && !sound) {
    final files = await ImagePicker().pickMultipleMedia(limit: 20);
    for (final f in files) {
      try {
        added.add(await library.importXFile(f));
      } on UnsupportedMediaException {
        rejected.add(f.name);
      }
    }
  } else {
    final files = await FilePicker.pickFiles(
      dialogTitle: sound ? 'Attach a sound file' : 'Attach photos, videos or sound',
      type: FileType.custom,
      allowedExtensions: sound ? MediaLibrary.audioExtensions : MediaLibrary.supportedExtensions,
    );
    for (final f in files) {
      try {
        added.add(await library.importBytes(await f.readAsBytes(), fileName: f.name));
      } on UnsupportedMediaException {
        rejected.add(f.name);
      }
    }
  }
  return (added: added, rejected: rejected);
}

/// Opens the picker ([mediaPickerProvider]) and attaches the chosen photos,
/// videos or sound files to thread part [part] (0, the first, by default).
Future<void> pickAndAttachMedia(BuildContext context, WidgetRef ref, {int part = 0}) async {
  final notifier = ref.read(composerProvider.notifier);
  final MediaPick? pick;
  try {
    pick = await ref.read(mediaPickerProvider)(context);
  } on Object catch (e) {
    if (context.mounted) showToast(context, 'Could not open the picker: $e', icon: Icons.error_outline_rounded);
    return;
  }
  if (pick == null) return;
  notifier.addMedia(pick.added, part: part);
  if (pick.rejected.isNotEmpty && context.mounted) {
    showToast(context, '${pick.rejected.length} file(s) skipped: only images, videos and sound files can be attached', icon: Icons.info_outline_rounded);
  }
}

enum _PhoneSource { library, paste, sound }

/// Phones: photos and videos (the photo library), a copied photo, or a sound
/// file (Files). Null when dismissed.
Future<_PhoneSource?> _askPhoneSource(BuildContext context) => showModalBottomSheet<_PhoneSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Photos and videos'),
            onTap: () => Navigator.pop(context, _PhoneSource.library),
          ),
          ListTile(
            leading: const Icon(Icons.content_paste_rounded),
            title: const Text(pastePhotoLabel),
            onTap: () => Navigator.pop(context, _PhoneSource.paste),
          ),
          ListTile(
            leading: const Icon(Icons.audio_file_outlined),
            title: const Text('Sound file'),
            subtitle: const Text('MP3, M4A, WAV, FLAC, AIFF, Ogg'),
            onTap: () => Navigator.pop(context, _PhoneSource.sound),
          ),
          const SizedBox(height: Space.sm),
        ]),
      ),
    );

/// Attaches files dropped onto the editor of thread part [part] (0, the
/// first, by default).
Future<void> attachDroppedFiles(BuildContext context, WidgetRef ref, List<XFile> files, {int part = 0}) async {
  final library = ref.read(servicesProvider).media;
  final added = <MediaAttachment>[];
  var rejected = 0;
  for (final f in files) {
    try {
      added.add(await library.importXFile(f));
    } on UnsupportedMediaException {
      rejected++;
    } on Object {
      rejected++;
    }
  }
  ref.read(composerProvider.notifier).addMedia(added, part: part);
  if (rejected > 0 && context.mounted) {
    showToast(context, '$rejected file(s) skipped: only images, videos and sound files can be attached', icon: Icons.info_outline_rounded);
  }
}

void _noPhotoToPaste(BuildContext context) => showToast(context, 'No photo to paste. Copy one first.', icon: Icons.info_outline_rounded);

/// The pasted picture or photos, in the library.
Future<MediaPick> _importPasted(PastedMedia pasted, MediaLibrary library) async {
  final stamp = DateFormat('yyyy-MM-dd HH.mm.ss').format(DateTime.now());
  final png = pasted.png;
  final photos = [if (png != null) (bytes: png, mime: 'image/png'), ...pasted.photos];
  final added = <MediaAttachment>[];
  final rejected = <String>[];
  for (final (i, photo) in photos.indexed) {
    final ext = switch (photo.mime.split('/').last) { 'jpeg' || 'jpg' => 'jpg', final other => other };
    final name = 'Pasted image $stamp${photos.length == 1 ? '' : ' ${i + 1}'}.$ext';
    try {
      added.add(await library.importBytes(photo.bytes, fileName: name, mimeHint: photo.mime));
    } on UnsupportedMediaException {
      rejected.add(name);
    }
  }
  return (added: added, rejected: rejected);
}

/// "Paste photo" in a text field's menu on a phone, into thread part [part].
Future<void> pastePhoto(BuildContext context, WidgetRef ref, {int part = 0}) async {
  if (!await pasteMedia(context, ref, part: part) && context.mounted) _noPhotoToPaste(context);
}

/// Attaches a picture the phone's keyboard inserted (a GIF, a sticker, a
/// photo from its clipboard strip) to thread part [part].
Future<void> attachKeyboardImage(BuildContext context, WidgetRef ref, KeyboardInsertedContent content, {int part = 0}) async {
  final bytes = content.data;
  if (bytes == null || bytes.isEmpty) {
    showToast(context, 'The keyboard sent no picture. Use Add media instead.', icon: Icons.info_outline_rounded);
    return;
  }
  await _attachPasted(context, ref, PastedMedia(photos: [(bytes: bytes, mime: content.mimeType)]), part);
}

/// Ctrl+V / ⌘V in the composer: attaches a pasted picture (a screenshot,
/// "Copy image" in a browser) or photos and videos copied in Explorer or
/// Finder to thread part [part]. Returns false when the clipboard holds none,
/// so the paste goes on as text.
Future<bool> pasteMedia(BuildContext context, WidgetRef ref, {int part = 0}) async {
  final pasted = await ClipboardMedia.readImage();
  if (pasted == null || !context.mounted) return false;
  if (pasted.files.isNotEmpty) {
    final media = [
      for (final p in pasted.files)
        if (MediaLibrary.supportedExtensions.contains(p.split('.').last.toLowerCase())) p,
    ];
    if (media.isEmpty) return false;
    await attachDroppedFiles(context, ref, [for (final p in media) XFile(p)], part: part);
    return true;
  }
  await _attachPasted(context, ref, pasted, part);
  return true;
}

Future<void> _attachPasted(BuildContext context, WidgetRef ref, PastedMedia pasted, int part) async {
  final library = ref.read(servicesProvider).media;
  final notifier = ref.read(composerProvider.notifier);
  try {
    final pick = await _importPasted(pasted, library);
    notifier.addMedia(pick.added, part: part);
    if (pick.rejected.isNotEmpty && context.mounted) {
      showToast(context, '${pick.rejected.length} pasted file(s) skipped: not a photo NEFORUM can attach', icon: Icons.info_outline_rounded);
    }
  } on Object catch (e) {
    if (context.mounted) showToast(context, 'Could not attach the pasted image: $e', icon: Icons.error_outline_rounded);
  }
}

/// Horizontal, reorderable strip of attachments with remove and alt-text
/// controls, plus an "Add" tile. It scrolls sideways: on a phone a swipe goes
/// through the media and a long press picks an item up to reorder it.
class MediaTray extends ConsumerWidget {
  const MediaTray({super.key, this.part});

  /// 1.4.3: thread media. The thread part whose media this tray shows and
  /// adds to (0 is the first, [ComposerState.mediaOfPart]); null for every
  /// attachment of the post, added to the first part.
  final int? part;

  static const double _size = 104;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final part = this.part;
    // Text edits leave these three as they are, so typing does not rebuild
    // the tray.
    ref.watch(composerProvider.select((c) => (c.media, c.mediaParts, c.additionalParts.length)));
    final c = ref.read(composerProvider);
    final media = part == null ? c.media : c.mediaOfPart(part);
    final notifier = ref.read(composerProvider.notifier);
    if (media.isEmpty) return const SizedBox.shrink();
    // Touch screens: a drag that starts on an item scrolls the tray, a long
    // press reorders. With a mouse, a drag reorders at once.
    final touch = Env.isMobile;
    return SizedBox(
      key: ValueKey('media-tray-${part ?? 'post'}'),
      height: _size + 8,
      child: ReorderableListView.builder(
        scrollDirection: Axis.horizontal,
        buildDefaultDragHandles: false,
        itemCount: media.length,
        onReorderItem: part == null ? notifier.moveMedia : (from, to) => notifier.moveMediaInPart(part, from, to),
        proxyDecorator: (child, _, _) => Material(color: Colors.transparent, child: child),
        footer: Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 4),
          child: _AddTile(
            key: ValueKey('media-tray-add-${part ?? 0}'),
            size: _size,
            onTap: () => pickAndAttachMedia(context, ref, part: part ?? 0),
          ),
        ),
        itemBuilder: (context, i) {
          final m = media[i];
          final item = _MediaItem(media: m, size: _size, onRemove: () => notifier.removeMedia(m.id));
          return Padding(
            key: ValueKey(m.id),
            padding: const EdgeInsets.fromLTRB(0, 4, Space.sm, 4),
            child: touch ? ReorderableDelayedDragStartListener(index: i, child: item) : ReorderableDragStartListener(index: i, child: item),
          );
        },
      ),
    );
  }
}

class _MediaItem extends ConsumerStatefulWidget {
  const _MediaItem({required this.media, required this.size, required this.onRemove});
  final MediaAttachment media;
  final double size;
  final VoidCallback onRemove;

  @override
  ConsumerState<_MediaItem> createState() => _MediaItemState();
}

class _MediaItemState extends ConsumerState<_MediaItem> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final m = widget.media;
    final hasAlt = (m.altText ?? '').isNotEmpty;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: SystemMouseCursors.grab,
      child: Stack(children: [
        MediaThumb(m, size: widget.size, showAltTag: false),
        Positioned(
          right: 5,
          top: 5,
          child: _RoundIcon(icon: Icons.close_rounded, tooltip: 'Remove', onTap: widget.onRemove),
        ),
        // In a thread: which part shows this attachment, and a menu to move it.
        if (ref.watch(composerProvider.select((c) => c.additionalParts.length)) case final more when more > 0)
          Positioned(
            left: 5,
            top: 5,
            child: _PartChip(
              part: ref.watch(composerProvider.select((c) => c.partOfMedia(m.id))).clamp(0, more),
              count: more + 1,
              onSelected: (part) => ref.read(composerProvider.notifier).setMediaPart(m.id, part),
            ),
          )
        // 1.4.3: in one long post, the paragraph this file is linked to.
        else if (ref.watch(composerProvider.select((c) => ParagraphMedia.paragraphOf(c.postParagraphMedia, m.id))) case final paragraph?)
          Positioned(
            left: 5,
            top: 5,
            child: Tooltip(
              message: 'Linked to paragraph ${paragraph + 1}: tap to change',
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  key: ValueKey('paragraph-chip-${m.id}'),
                  onTap: () => showParagraphMediaSheet(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.62), borderRadius: Radii.rXs),
                    child: Text('¶ ${paragraph + 1}', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.white)),
                  ),
                ),
              ),
            ),
          ),
        // A sound file has no picture to describe: it has track details.
        if (m.isAudio && !m.generated)
          Positioned(
            left: 5,
            bottom: 5,
            child: _TagChip(
              hasTags: m.audioTags != null || ref.watch(composerProvider.select((c) => c.audioDetails.containsKey(m.id))),
              // This file's own details, whichever sound file of the post it is.
              onTap: () => showTrackDetailsEditor(context, mediaId: m.id),
            ),
          ),
        if (!m.isAudio)
          Positioned(
            left: 5,
            bottom: 5,
            child: AnimatedOpacity(
              duration: Motion.fast,
              opacity: hasAlt || _hover || !Env.isDesktop ? 1 : 0.85,
              child: _AltButton(
                hasAlt: hasAlt,
                onTap: () async {
                  final alt = await showAltTextDialog(context, m);
                  if (alt != null) ref.read(composerProvider.notifier).setAltText(m.id, alt);
                },
              ),
            ),
          ),
      ]),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon, required this.tooltip, required this.onTap});
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.62), shape: Radii.circleShape),
              child: Icon(icon, size: 15, color: Colors.white),
            ),
          ),
        ),
      );
}

/// "Part 2" on an attachment of a thread; picking another part moves it.
class _PartChip extends StatelessWidget {
  const _PartChip({required this.part, required this.count, required this.onSelected});

  /// From 0.
  final int part;
  final int count;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => PopupMenuButton<int>(
        tooltip: 'Choose the part of the thread this goes with',
        initialValue: part,
        onSelected: onSelected,
        itemBuilder: (_) => [
          for (var i = 0; i < count; i++) PopupMenuItem(value: i, child: Text('Part ${i + 1}')),
        ],
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.62), borderRadius: Radii.rXs),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text('Part ${part + 1}', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.white)),
            const Icon(Icons.arrow_drop_down_rounded, size: 13, color: Colors.white),
          ]),
        ),
      );
}

class _AltButton extends StatelessWidget {
  const _AltButton({required this.hasAlt, required this.onTap});
  final bool hasAlt;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return Tooltip(
      message: hasAlt ? 'Edit description' : 'Add a description for people using screen readers',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
            decoration: BoxDecoration(
              color: hasAlt ? Colors.black.withValues(alpha: 0.62) : nf.warning,
              borderRadius: Radii.rXs,
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(hasAlt ? Icons.check_rounded : Icons.add_rounded, size: 11, color: hasAlt ? Colors.white : Colors.black),
              const SizedBox(width: 2),
              Text('ALT', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.5, color: hasAlt ? Colors.white : Colors.black)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// "TAGS" on a sound file: opens its track details.
class _TagChip extends StatelessWidget {
  const _TagChip({required this.hasTags, required this.onTap});
  final bool hasTags;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: hasTags ? 'Edit the track details' : 'Add track details: title, artist, album, cover',
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            key: const ValueKey('track-tags-chip'),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.62), borderRadius: Radii.rXs),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(hasTags ? Icons.check_rounded : Icons.add_rounded, size: 11, color: Colors.white),
                const SizedBox(width: 2),
                const Text('TAGS', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.5, color: Colors.white)),
              ]),
            ),
          ),
        ),
      );
}

class _AddTile extends StatelessWidget {
  const _AddTile({super.key, required this.size, required this.onTap});
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return Tooltip(
      message: 'Add photos, videos or sound',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: NfWell(
              dashed: true,
              radius: Radii.circular(size * 0.14),
              padding: EdgeInsets.zero,
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.add_photo_alternate_outlined, color: nf.textMuted, size: 24),
                  const SizedBox(height: Space.xs),
                  Text('Add', style: context.text.labelSmall?.copyWith(color: nf.textMuted)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Alt-text editor with a large preview. Returns the new text, or null when
/// cancelled.
Future<String?> showAltTextDialog(BuildContext context, MediaAttachment media) {
  return showDialog<String>(context: context, builder: (_) => _AltDialog(media: media));
}

class _AltDialog extends StatefulWidget {
  const _AltDialog({required this.media});
  final MediaAttachment media;

  @override
  State<_AltDialog> createState() => _AltDialogState();
}

class _AltDialogState extends State<_AltDialog> {
  late final _c = TextEditingController(text: widget.media.altText ?? '');
  static const _max = 1500;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final len = _c.text.characters.length;
    final wide = !context.isCompact;
    final preview = MediaThumb(widget.media, size: wide ? 260 : 200, aspect: widget.media.aspectRatio?.clamp(0.6, 1.8), fit: BoxFit.contain);
    final form = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text('Describe this ${widget.media.isVideo ? 'video' : 'image'}', style: context.text.headlineSmall),
      const SizedBox(height: Space.xs),
      Text(
        'Alt text helps people who use screen readers. Say what matters: who or what is shown, any text in it, and why it is there.',
        style: context.text.bodySmall,
      ),
      const SizedBox(height: Space.lg),
      EmojiTargetField(
        controller: _c,
        onChanged: (_) => setState(() {}),
        isDefault: true,
        child: TextField(
          contextMenuBuilder: nfEditMenu,
          controller: _c,
          autofocus: true,
          minLines: 4,
          maxLines: 8,
          maxLength: _max,
          buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(hintText: 'e.g. A wooden workbench with a vintage lathe under warm light'),
        ),
      ),
      const SizedBox(height: Space.xs),
      Row(children: [
        const EmojiButton(size: 32),
        const Spacer(),
        Text('$len / $_max', style: monoStyle(context, size: 11.5, color: len > _max * 0.9 ? nf.warning : nf.textFaint)),
      ]),
    ]);
    return AlertDialog(
      contentPadding: const EdgeInsets.fromLTRB(Space.xxl, Space.xxl, Space.xxl, Space.md),
      content: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: wide ? 720 : 420),
        child: SingleChildScrollView(
          child: wide
              ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  preview,
                  const SizedBox(width: Space.xxl),
                  Expanded(child: form),
                ])
              : Column(mainAxisSize: MainAxisSize.min, children: [Center(child: preview), const SizedBox(height: Space.lg), form]),
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(Space.xxl, 0, Space.xxl, Space.xl),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: TextButton.styleFrom(foregroundColor: nf.textMuted),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: () => Navigator.pop(context, _c.text.trim()), child: const Text('Save')),
      ],
    );
  }
}
