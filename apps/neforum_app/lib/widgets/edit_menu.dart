import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// 1.5: the menu of a text field on a phone, for [TextField.contextMenuBuilder].
/// It always offers Paste.
///
/// Flutter leaves Paste out when the clipboard holds a photo and no text, and
/// also when the phone has not yet said that there is text as the menu opens
/// (the open menu never gets it later). "Scan Text" was then the only choice
/// on an iPhone. Offering Paste reads nothing, so iOS shows no "would like to
/// paste" question until it is tapped.
Widget nfEditMenu(BuildContext context, EditableTextState state) => _menu(context, state, null);

/// [nfEditMenu] with "Paste photo", which runs [onPastePhoto], for fields
/// whose post takes attachments. Phones only: on a computer Ctrl+V / ⌘V does
/// both. Build it once per field, not in build(): iOS shows the open menu
/// again when an item's callback changes.
EditableTextContextMenuBuilder nfEditMenuWithPhoto(VoidCallback onPastePhoto) =>
    (context, state) => _menu(context, state, onPastePhoto);

const String pastePhotoLabel = 'Paste photo';

bool get _phone => defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android;

Widget _menu(BuildContext context, EditableTextState state, VoidCallback? onPastePhoto) {
  final canPaste = _phone && !kIsWeb && !state.widget.readOnly;
  final obscure = state.widget.obscureText;
  if (SystemContextMenu.isSupportedByField(state)) {
    final items = SystemContextMenu.getDefaultItems(state);
    if (obscure) {
      items.removeWhere((i) => i is IOSSystemContextMenuItemCopy || i is IOSSystemContextMenuItemCut);
    }
    if (canPaste) {
      var at = items.indexWhere((i) => i is IOSSystemContextMenuItemPaste);
      if (at < 0) {
        at = items.lastIndexWhere((i) => i is IOSSystemContextMenuItemCopy || i is IOSSystemContextMenuItemCut) + 1;
        items.insert(at, const IOSSystemContextMenuItemPaste());
      }
      if (onPastePhoto != null) {
        items.insert(at + 1, IOSSystemContextMenuItemCustom(title: pastePhotoLabel, onPressed: onPastePhoto));
      }
    }
    return SystemContextMenu.editableText(editableTextState: state, items: items);
  }
  final items = [...state.contextMenuButtonItems];
  if (obscure) {
    items.removeWhere((i) => i.type == ContextMenuButtonType.copy || i.type == ContextMenuButtonType.cut);
  }
  if (canPaste) {
    var at = items.indexWhere((i) => i.type == ContextMenuButtonType.paste);
    if (at < 0) {
      at = items.lastIndexWhere((i) => i.type == ContextMenuButtonType.copy || i.type == ContextMenuButtonType.cut) + 1;
      items.insert(
        at,
        ContextMenuButtonItem(type: ContextMenuButtonType.paste, onPressed: () => state.pasteText(SelectionChangedCause.toolbar)),
      );
    }
    if (onPastePhoto != null) {
      items.insert(
        at + 1,
        ContextMenuButtonItem(
          label: pastePhotoLabel,
          onPressed: () {
            state.hideToolbar();
            onPastePhoto();
          },
        ),
      );
    }
  }
  return AdaptiveTextSelectionToolbar.buttonItems(anchors: state.contextMenuAnchors, buttonItems: items);
}
