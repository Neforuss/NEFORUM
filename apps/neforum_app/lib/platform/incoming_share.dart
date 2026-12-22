import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'env.dart';

@immutable
class IncomingShareFile {
  const IncomingShareFile({
    required this.path,
    required this.mimeType,
    required this.fileName,
  });
  final String path;
  final String mimeType;
  final String fileName;
}

@immutable
class IncomingShare {
  const IncomingShare({
    this.text,
    this.files = const [],
    this.skippedFiles = const [],
  });
  final String? text;
  final List<IncomingShareFile> files;
  final List<String> skippedFiles;

  factory IncomingShare.fromMap(Map<Object?, Object?> map) => IncomingShare(
    text: map['text'] as String?,
    files: [
      for (final raw in map['files'] is List ? map['files'] as List : const [])
        if (raw is Map)
          IncomingShareFile(
            path: raw['path'] as String,
            mimeType: raw['mimeType'] as String? ?? 'application/octet-stream',
            fileName: raw['fileName'] as String? ?? 'Shared file',
          ),
    ],
    skippedFiles: [
      for (final name
          in map['skippedFiles'] is List
              ? map['skippedFiles'] as List
              : const [])
        if (name is String) name,
    ],
  );
}

abstract final class IncomingShareChannel {
  static const MethodChannel channel = MethodChannel('neforum/incoming_share');
  static final StreamController<IncomingShare> _incoming =
      StreamController<IncomingShare>.broadcast();
  static Stream<IncomingShare> get incoming => _incoming.stream;
  static bool get supported => Env.isAndroid;
  static bool _listening = false;

  static void start() {
    if (!supported || _listening) return;
    _listening = true;
    channel.setMethodCallHandler((call) async {
      if (call.method == 'available') {
        (await takePending()).forEach(_incoming.add);
      }
    });
  }

  /// The shares waiting on the Android side. Each is handed over once.
  static Future<List<IncomingShare>> takePending() async {
    if (!supported) return const [];
    start();
    final shares = <IncomingShare>[];
    try {
      while (true) {
        final map = await channel.invokeMapMethod<Object?, Object?>(
          'takePending',
        );
        if (map == null) break;
        shares.add(IncomingShare.fromMap(map));
      }
    } on MissingPluginException {
      // No Android side (tests).
    } on PlatformException catch (e) {
      debugPrint('Could not read an incoming share: ${e.message}');
    }
    return shares;
  }

  @visibleForTesting
  static void addTestShare(IncomingShare share) => _incoming.add(share);
}
