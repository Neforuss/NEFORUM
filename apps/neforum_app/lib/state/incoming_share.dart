import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:neforum_core/neforum_core.dart';

import '../platform/incoming_share.dart';
import 'composer.dart';
import 'providers.dart';

enum IncomingShareChoice { add, startNew }

@immutable
class IncomingShareState {
  const IncomingShareState({this.processing = false, this.queue = const []});
  final bool processing;
  final List<IncomingShare> queue;
}

class IncomingShareNotifier extends Notifier<IncomingShareState> {
  StreamSubscription<IncomingShare>? _subscription;

  @override
  IncomingShareState build() {
    IncomingShareChannel.start();
    _subscription = IncomingShareChannel.incoming.listen(enqueue);
    ref.onDispose(() => _subscription?.cancel());
    return const IncomingShareState();
  }

  void enqueue(IncomingShare share) {
    state = IncomingShareState(
      processing: state.processing,
      queue: [...state.queue, share],
    );
  }

  Future<void> takePending() async {
    final pending = await IncomingShareChannel.takePending();
    if (pending != null) enqueue(pending);
  }

  Future<({List<MediaAttachment> added, List<String> skipped})> importFiles(
    IncomingShare share,
  ) async {
    final library = ref.read(servicesProvider).media;
    final added = <MediaAttachment>[];
    final skipped = <String>[...share.skippedFiles];
    for (final file in share.files) {
      try {
        added.add(
          await library.importNativePath(
            file.path,
            fileName: file.fileName,
            mimeHint: file.mimeType,
          ),
        );
      } on Object {
        skipped.add(file.fileName);
      }
    }
    return (added: added, skipped: skipped);
  }

  Future<List<String>> apply(
    IncomingShare share,
    IncomingShareChoice choice,
  ) async {
    final composer = ref.read(composerProvider.notifier);
    if (choice == IncomingShareChoice.startNew) {
      composer.reset(keepTargets: false);
    }
    final imported = await importFiles(share);
    if (imported.added.isNotEmpty) composer.addMedia(imported.added);
    final text = share.text?.trim();
    if (text != null && text.isNotEmpty) {
      final uri = Uri.tryParse(text);
      if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
        if ((ref.read(composerProvider).link ?? '').isEmpty) {
          composer.setLink(text);
        }
      } else {
        final old = ref.read(composerProvider).text;
        composer.setText(old.isEmpty ? text : '$old\n\n$text');
      }
    }
    return imported.skipped;
  }

  void removeFirst() {
    if (state.queue.isEmpty) return;
    state = IncomingShareState(
      processing: state.processing,
      queue: state.queue.sublist(1),
    );
  }

}

final incomingShareProvider =
    NotifierProvider<IncomingShareNotifier, IncomingShareState>(
      IncomingShareNotifier.new,
    );
