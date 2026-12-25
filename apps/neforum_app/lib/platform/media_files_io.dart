import 'dart:io';

import 'package:path/path.dart' as p;

String? newMediaFilePath(String? dataDir, String id, String extension) {
  if (dataDir == null) return null;
  final ext = extension.startsWith('.') ? extension : '.$extension';
  return p.join(dataDir, 'media', '$id$ext');
}

Future<int> mediaFileLength(String path) async {
  try {
    return await File(path).length();
  } on FileSystemException {
    return 0;
  }
}

void writeMediaFileSync(String path, List<int> bytes) {
  final file = File(path);
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(bytes, flush: true);
}

Future<void> deleteMediaFile(String path) async {
  try {
    await File(path).delete();
  } on FileSystemException {
    // Already gone.
  }
}

Future<String?> copyNativeMediaFile(String source, String? dataDir, String id, String extension) async {
  if (dataDir == null) return null;
  final ext = extension.startsWith('.') ? extension : '.$extension';
  final target = File(p.join(dataDir, 'media', '$id$ext'));
  await target.parent.create(recursive: true);
  try {
    // The same private storage: moving a long video there takes no time.
    try {
      await File(source).rename(target.path);
      return target.path;
    } on FileSystemException {
      // Another volume: copy.
    }
    await File(source).openRead().pipe(target.openWrite());
    await deleteMediaFile(source);
    return target.path;
  } on FileSystemException {
    if (await target.exists()) await target.delete();
    return null;
  }
}
