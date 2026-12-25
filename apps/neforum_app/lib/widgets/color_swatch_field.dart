import 'package:neforum_app/widgets/edit_menu.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart' show monoStyle;
import '../theme/tokens.dart';
import 'color_wheel.dart';
import 'selection_marks.dart' show swatchCheck;

/// Colours offered as swatches for colours the user picks for pictures (ARGB).
const List<int> kPictureColorSwatches = [
  0xFFFFFFFF,
  0xFF000000,
  0xFFFFFF00,
  0xFF7D00FF,
  0xFFFF3B30,
  0xFFFF9500,
  0xFF34C759,
  0xFF0A84FF,
  0xFFFF2D55,
];

/// Picks an opaque colour for a picture (a card's tint or gradient): a row of
/// swatches, "Custom colour" for any colour on the [ColorWheel], and a hex
/// field. Every colour choice in the card editors goes through this one
/// widget.
class ColorSwatchField extends StatefulWidget {
  const ColorSwatchField({super.key, required this.value, required this.onChanged, required this.label, this.swatches = kPictureColorSwatches});

  /// ARGB; the alpha is ignored.
  final int value;
  final ValueChanged<int> onChanged;

  /// What the colour is for, for screen readers ("Tint").
  final String label;
  final List<int> swatches;

  @override
  State<ColorSwatchField> createState() => _ColorSwatchFieldState();
}

class _ColorSwatchFieldState extends State<ColorSwatchField> {
  late final TextEditingController _hex = TextEditingController(text: _hexOf(widget.value));

  static String _hexOf(int argb) => (argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();

  @override
  void didUpdateWidget(ColorSwatchField old) {
    super.didUpdateWidget(old);
    final shown = int.tryParse(_hex.text, radix: 16);
    if ((widget.value & 0xFFFFFF) != shown) _hex.text = _hexOf(widget.value);
  }

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _typed(String text) {
    if (text.length != 6) return;
    final v = int.tryParse(text, radix: 16);
    if (v != null) widget.onChanged(0xFF000000 | v);
  }

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final current = widget.value | 0xFF000000;
    return Wrap(spacing: Space.sm, runSpacing: Space.sm, crossAxisAlignment: WrapCrossAlignment.center, children: [
      for (final c in widget.swatches)
        Semantics(
          button: true,
          selected: c == current,
          label: '${widget.label} #${_hexOf(c)}',
          child: InkWell(
            customBorder: Radii.circleBorder,
            onTap: () => widget.onChanged(c),
            child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: Color(c),
                shape: Radii.circleShape,
                border: Border.all(color: c == current ? nf.accent : nf.borderStrong, width: c == current ? 3 : 1),
              ),
              // 1.4.3: not by the ring alone.
              child: c == current ? swatchCheck(Color(c), size: 12) : null,
            ),
          ),
        ),
      // 1.4.3: colours. Named, so the wheel is easy to find.
      TextButton.icon(
        key: const Key('color-swatch-field-wheel'),
        icon: const Icon(Icons.palette_outlined, size: 18),
        label: const Text('Custom colour'),
        onPressed: () async {
          final picked = await _pickOnWheel(context, Color(current), widget.label);
          if (picked != null) widget.onChanged(picked.toARGB32() | 0xFF000000);
        },
      ),
      SizedBox(
        width: 112,
        child: TextField(
          contextMenuBuilder: nfEditMenu,
          controller: _hex,
          style: monoStyle(context),
          maxLength: 6,
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9a-fA-F]'))],
          decoration: InputDecoration(
            isDense: true,
            counterText: '',
            prefixText: '#',
            labelText: '${widget.label} hex',
            prefixIcon: Padding(
              padding: const EdgeInsets.all(Space.sm),
              child: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(color: Color(current), shape: Radii.circleShape, border: Border.all(color: nf.borderStrong)),
              ),
            ),
            prefixIconConstraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
          onChanged: _typed,
        ),
      ),
    ]);
  }
}

/// Any colour, picked on the [ColorWheel]; null when the user cancels.
Future<Color?> _pickOnWheel(BuildContext context, Color start, String label) {
  var color = start;
  return showDialog<Color>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(label),
      content: StatefulBuilder(
        builder: (context, setState) => Column(mainAxisSize: MainAxisSize.min, children: [
          ColorWheel(color: color, onChanged: (c) => setState(() => color = c)),
          const SizedBox(height: Space.md),
          Container(
            height: 28,
            decoration: BoxDecoration(color: color, borderRadius: Radii.rSm, border: Border.all(color: context.nf.borderStrong)),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, color), child: const Text('Use this colour')),
      ],
    ),
  );
}
