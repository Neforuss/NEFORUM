import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../platform/env.dart';
import '../../state/composer.dart';
import '../../state/providers.dart';
import '../../state/saved_text.dart';
import '../../theme/tokens.dart';
import '../../widgets/anchored_menu.dart';
import '../../widgets/buttons.dart';
import '../../widgets/edit_menu.dart';
import 'emoji_insert.dart';

/// Opens saved phrases, links and hashtag groups: a panel beside the button
/// on a computer, a sheet on a phone. One tap inserts into the field last used.
class SavedTextButton extends ConsumerStatefulWidget {
  const SavedTextButton({super.key, this.size = 38});
  final double size;

  @override
  ConsumerState<SavedTextButton> createState() => _SavedTextButtonState();
}

class _SavedTextButtonState extends ConsumerState<SavedTextButton> {
  final OverlayPortalController _panel = OverlayPortalController();

  /// Something is being written in the panel: a stray click must not lose it.
  bool _writing = false;

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    // With an item's menu open, Escape closes that menu only.
    if (AnchoredMenuButton.anyOpen) return false;
    if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.escape && _panel.isShowing) {
      _closePanel();
      return true;
    }
    return false;
  }

  void _closePanel() {
    if (!_panel.isShowing) return;
    HardwareKeyboard.instance.removeHandler(_onKey);
    _writing = false;
    setState(_panel.hide);
    EmojiTargets.refocus(ModalRoute.of(context));
  }

  /// Puts [item] in the post: hashtags with its hashtags, the rest at the
  /// cursor of the field last used. The focus goes back when the panel closes,
  /// so on a phone the keyboard does not come up over the sheet.
  void _use(SavedText item) {
    if (item.kind == SavedTextKind.hashtags) {
      final notifier = ref.read(composerProvider.notifier);
      notifier.setTags(mergeHashtags(ref.read(composerProvider).tags, item.text));
      return;
    }
    final target = EmojiTargets.resolve(ModalRoute.of(context));
    if (target != null) insertAtCursor(target.controller, item.text, onChanged: target.onChanged);
  }

  Future<void> _open() async {
    if (Env.isDesktop && !context.isCompact) {
      if (_panel.isShowing) {
        _closePanel();
      } else {
        HardwareKeyboard.instance.addHandler(_onKey);
        setState(_panel.show);
      }
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) {
        final keyboard = MediaQuery.viewInsetsOf(sheet).bottom;
        final room = MediaQuery.sizeOf(sheet).height - keyboard;
        return Padding(
          padding: EdgeInsets.only(bottom: keyboard),
          child: SizedBox(
            height: room < 420 ? room : (room * 0.66).clamp(380.0, 560.0),
            child: SavedTextPanel(
              onClose: () => Navigator.pop(sheet),
              onUse: (item) {
                _use(item);
                Navigator.pop(sheet);
              },
            ),
          ),
        );
      },
    );
    if (mounted) EmojiTargets.refocus(ModalRoute.of(context));
  }

  Widget _floating(BuildContext overlay) {
    final box = context.findRenderObject() as RenderBox?;
    final screen = MediaQuery.sizeOf(overlay);
    const margin = Space.sm;
    final width = (screen.width - margin * 2).clamp(0.0, 360.0);
    final height = (screen.height - margin * 2).clamp(0.0, 420.0);
    final at = box != null && box.hasSize ? box.localToGlobal(Offset.zero) : Offset.zero;
    final buttonHeight = box != null && box.hasSize ? box.size.height : 0.0;
    final below = at.dy + buttonHeight + height + margin <= screen.height;
    final top = below ? at.dy + buttonHeight + Space.xs : at.dy - height - Space.xs;
    return Positioned(
      left: at.dx.clamp(margin, screen.width - width - margin),
      top: top.clamp(margin, screen.height - height - margin),
      width: width,
      height: height,
      child: TextFieldTapRegion(
        onTapOutside: (_) {
          if (!_writing) _closePanel();
        },
        child: Material(
          key: const Key('saved-text-panel'),
          elevation: 8,
          color: overlay.nf.surface,
          shape: RoundedRectangleBorder(borderRadius: Radii.rLg, side: BorderSide(color: overlay.nf.border)),
          clipBehavior: Clip.antiAlias,
          child: SavedTextPanel(
            onClose: _closePanel,
            onWriting: (writing) => _writing = writing,
            onUse: (item) {
              _use(item);
              _closePanel();
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => OverlayPortal(
        overlayLocation: OverlayChildLocation.rootOverlay,
        controller: _panel,
        overlayChildBuilder: _floating,
        // A tap here is not a tap outside the text field: it keeps its focus.
        child: TextFieldTapRegion(
          child: ToolButton(
            key: const Key('saved-text-button'),
            icon: Icons.bookmarks_outlined,
            tooltip: 'Saved text',
            size: widget.size,
            active: _panel.isShowing,
            onPressed: _open,
          ),
        ),
      );
}

/// The saved items: pick, add, edit (name and text) and delete.
class SavedTextPanel extends ConsumerStatefulWidget {
  const SavedTextPanel({super.key, required this.onClose, required this.onUse, this.onWriting});
  final VoidCallback onClose;
  final ValueChanged<SavedText> onUse;

  /// An item is being written (true) or no longer (false).
  final ValueChanged<bool>? onWriting;

  @override
  ConsumerState<SavedTextPanel> createState() => _SavedTextPanelState();
}

class _SavedTextPanelState extends ConsumerState<SavedTextPanel> {
  SavedText? _editing;
  bool _adding = false;

  /// The item deleted last and where it was, for Undo.
  (int, SavedText)? _deleted;

  /// The list changes at once; the settings file follows.
  void _change(List<SavedText> Function(List<SavedText> items) change) =>
      unawaited(ref.read(settingsProvider.notifier).update((s) => s.copyWith(savedText: change([...s.savedText]))));

  void _write({SavedText? item, required bool on}) {
    widget.onWriting?.call(on);
    setState(() {
      _editing = item;
      _adding = on && item == null;
      _deleted = null;
    });
  }

  void _save(SavedText item) {
    _change((items) {
      final i = items.indexWhere((x) => x.id == item.id);
      if (i < 0) return items..add(item);
      return items..[i] = item;
    });
    _write(on: false);
  }

  void _delete(SavedText item) {
    final at = ref.read(settingsProvider).savedText.indexWhere((x) => x.id == item.id);
    if (at < 0) return;
    _change((items) => items..removeWhere((x) => x.id == item.id));
    setState(() => _deleted = (at, item));
  }

  void _undoDelete(int at, SavedText item) {
    _change((items) => items..insert(at.clamp(0, items.length), item));
    setState(() => _deleted = null);
  }

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    if (_adding || _editing != null) {
      return _SavedTextEditor(key: ValueKey(_editing?.id), initial: _editing, onCancel: () => _write(on: false), onSave: _save);
    }
    final items = ref.watch(settingsProvider.select((s) => s.savedText));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(Space.lg, Space.md, Space.sm, Space.sm),
        child: Row(children: [
          Expanded(child: Text('Saved text', style: context.text.titleMedium)),
          IconButton(onPressed: widget.onClose, tooltip: 'Close', icon: const Icon(Icons.close_rounded)),
        ]),
      ),
      Expanded(
        child: items.isEmpty
            ? Center(child: Text('Nothing saved yet', style: context.text.bodySmall?.copyWith(color: nf.textMuted)))
            // The panel's own Material is not the list's: ink stays inside it.
            : Material(
                type: MaterialType.transparency,
                child: ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (context, i) {
                    final item = items[i];
                    return ListTile(
                      key: ValueKey('saved-${item.id}'),
                      title: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(item.text, maxLines: 1, overflow: TextOverflow.ellipsis),
                      onTap: () => widget.onUse(item),
                      trailing: AnchoredMenuButton<String>(
                        key: ValueKey('saved-menu-${item.id}'),
                        tooltip: 'More for ${item.name}',
                        selected: null,
                        width: 160,
                        items: const [
                          AnchoredMenuItem(value: 'edit', label: 'Edit'),
                          AnchoredMenuItem(value: 'delete', label: 'Delete'),
                        ],
                        onSelected: (v) => v == 'edit' ? _write(item: item, on: true) : _delete(item),
                      ),
                    );
                  },
                ),
              ),
      ),
      Padding(
        padding: const EdgeInsets.all(Space.md),
        child: Row(children: [
          Expanded(
            child: OutlinedButton.icon(onPressed: () => _write(on: true), icon: const Icon(Icons.add_rounded, size: 18), label: const Text('Add')),
          ),
          if (_deleted case (final at, final item)) ...[
            const SizedBox(width: Space.sm),
            TextButton(onPressed: () => _undoDelete(at, item), child: const Text('Undo delete')),
          ],
        ]),
      ),
    ]);
  }
}

class _SavedTextEditor extends StatefulWidget {
  const _SavedTextEditor({super.key, required this.initial, required this.onCancel, required this.onSave});
  final SavedText? initial;
  final VoidCallback onCancel;
  final ValueChanged<SavedText> onSave;

  @override
  State<_SavedTextEditor> createState() => _SavedTextEditorState();
}

class _SavedTextEditorState extends State<_SavedTextEditor> {
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late final _text = TextEditingController(text: widget.initial?.text ?? '');
  late SavedTextKind _kind = widget.initial?.kind ?? SavedTextKind.phrase;

  @override
  void dispose() {
    _name.dispose();
    _text.dispose();
    super.dispose();
  }

  bool get _complete =>
      _name.text.trim().isNotEmpty && (_kind == SavedTextKind.hashtags ? parseHashtagGroup(_text.text).isNotEmpty : _text.text.trim().isNotEmpty);

  void _save() => widget.onSave(SavedText(
        id: widget.initial?.id ?? 'st-${DateTime.now().microsecondsSinceEpoch}',
        name: _name.text.trim(),
        // Spaces and line breaks around a phrase are the person's own.
        text: _kind == SavedTextKind.phrase ? _text.text : _text.text.trim(),
        kind: _kind,
      ));

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Space.lg),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(widget.initial == null ? 'Add saved text' : 'Edit saved text', style: context.text.titleMedium),
            const SizedBox(height: Space.md),
            TextField(
              contextMenuBuilder: nfEditMenu,
              controller: _name,
              decoration: const InputDecoration(hintText: 'Name'),
              autofocus: true,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: Space.md),
            SegmentedButton<SavedTextKind>(
              segments: const [
                ButtonSegment(value: SavedTextKind.phrase, label: Text('Phrase')),
                ButtonSegment(value: SavedTextKind.link, label: Text('Link')),
                ButtonSegment(value: SavedTextKind.hashtags, label: Text('Hashtags')),
              ],
              selected: {_kind},
              onSelectionChanged: (s) => setState(() => _kind = s.first),
              showSelectedIcon: false,
            ),
            const SizedBox(height: Space.md),
            TextField(
              contextMenuBuilder: nfEditMenu,
              controller: _text,
              minLines: 2,
              maxLines: 4,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: switch (_kind) {
                  SavedTextKind.phrase => 'Text',
                  SavedTextKind.link => 'Link',
                  SavedTextKind.hashtags => 'Hashtags',
                },
              ),
            ),
          ]),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(Space.lg, 0, Space.lg, Space.lg),
        child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          TextButton(onPressed: widget.onCancel, child: const Text('Cancel')),
          const SizedBox(width: Space.sm),
          FilledButton(onPressed: _complete ? _save : null, child: const Text('Save')),
        ]),
      ),
    ]);
  }
}
