import 'dart:io';

import 'package:neforum_core/neforum_core.dart';
import 'package:neforum_core/src/storage/json_file_store.dart';
import 'package:test/test.dart';

Post _post(String id) => Post(
      id: id,
      text: id,
      status: PostStatus.published,
      createdAt: DateTime.utc(2026, 12, 1),
      updatedAt: DateTime.utc(2026, 12, 1),
      targets: const [],
    );

void main() {
  late Directory dir;
  setUp(() async => dir = await Directory.systemTemp.createTemp('neforum-delete-all'));
  tearDown(() => dir.delete(recursive: true));

  test('many posts go in one write, and stay gone', () async {
    final path = '${dir.path}${Platform.pathSeparator}posts.json';
    final posts = JsonPostRepository(JsonFile(path));
    for (final id in ['a', 'b', 'c', 'd']) {
      await posts.upsert(_post(id));
    }
    var changes = 0;
    final sub = posts.changes.listen((_) => changes++);
    await posts.deleteAll(['a', 'c', 'c', 'missing']);
    await pumpEventQueue();
    expect(changes, 1, reason: 'one write, one change for cloud sync to compare');
    expect((await posts.all()).map((p) => p.id), unorderedEquals(['b', 'd']));
    expect((await JsonPostRepository(JsonFile(path)).all()).map((p) => p.id), unorderedEquals(['b', 'd']));

    await posts.deleteAll(['missing']);
    await pumpEventQueue();
    expect(changes, 1, reason: 'nothing to delete, nothing written');
    await sub.cancel();
  });
}
