import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:neforum_core/neforum_core.dart' hide Visibility;

import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../compose/preview_card.dart';

void showCalendarPreview(BuildContext context, WidgetRef ref, Post post) {
  final previews = ref.read(servicesProvider).publisher().preview(post);
  Widget panel(BuildContext context) => Material(
    color: context.nf.surfaceSunken,
    child: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(Space.lg),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(child: Text('Post previews', style: context.text.titleLarge)),
                const CloseButton(),
              ],
            ),
            Expanded(
              child: FutureBuilder(
                future: previews,
                builder: (context, snapshot) {
                  if (snapshot.hasError) return const Center(child: Text('Could not load previews'));
                  final items = snapshot.data;
                  if (items == null) return const Center(child: CircularProgressIndicator());
                  return ListView(
                    children: [
                      if (items.length < post.targets.length || items.isEmpty) const Text('Some accounts are unavailable'),
                      for (final item in items)
                        Padding(
                          padding: const EdgeInsets.only(bottom: Space.md),
                          child: SavedPreviewCard(preview: item),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
  if (context.isCompact) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (context) => FractionallySizedBox(heightFactor: 0.9, child: panel(context)),
    );
  } else {
    showDialog<void>(
      context: context,
      builder: (context) => Align(
        alignment: AlignmentDirectional.centerEnd,
        child: SizedBox(width: 480, child: panel(context)),
      ),
    );
  }
}
