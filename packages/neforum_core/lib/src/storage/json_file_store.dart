import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:path/path.dart' as p;

import '../model/account.dart';
import '../model/post.dart';
import '../publish/publish_journal.dart';
import '../publish/sign_in_warnings.dart';
import '../util/logger.dart';
import 'repositories.dart';
import 'secret_store.dart';
import 'sign_in_status_store.dart';

/// JSON-file persistence: one small file per store in [directory], written
/// atomically (temp file + rename). Used by the CLI and, on desktop/mobile,
/// by the app for everything except secrets (which go to the OS keychain).
///
/// Files: `accounts.json`, `posts.json`, `quota.json`, `secrets.json`,
/// `publish-journal.json`, `sign-in-status.json`, `sign-in-warnings.json`.
class JsonFileStore {
  JsonFileStore(this.directory, {String? process})
      : accounts = JsonAccountRepository(JsonFile(p.join(directory, 'accounts.json'))),
        posts = JsonPostRepository(JsonFile(p.join(directory, 'posts.json'))),
        quota = JsonQuotaRepository(JsonFile(p.join(directory, 'quota.json'))),
        secrets = JsonSecretStore(JsonFile(p.join(directory, 'secrets.json'))),
        publishJournal = openPublishJournal(directory, process: process),
        signInStatus = openSignInStatus(directory),
        signInWarnings = openSignInWarnings(directory);

  final String directory;
  final JsonAccountRepository accounts;
  final JsonPostRepository posts;
  final JsonQuotaRepository quota;
  final JsonSecretStore secrets;

  /// The publish runs of this process and of every other isolate that
  /// opened the same directory.
  final PublishJournal publishJournal;

  /// What this device last worked out about each account's sign-in.
  final SignInStatusStore signInStatus;

  /// Which sign-in warnings this device already gave.
  final SignInWarningStore signInWarnings;

  /// The record of sign-in warnings in [directory]. Device-only, like the
  /// status. Every read goes to the file, since background isolates write it too.
  static SignInWarningStore openSignInWarnings(String directory) {
    final file = JsonFile(p.join(directory, 'sign-in-warnings.json'), writeAttempts: 3);
    return SignInWarningStore(read: file.read, write: file.write);
  }

  /// The sign-in status in [directory]. Device-only: never synced or exported.
  /// Every read goes to the file, since background isolates write it too.
  static SignInStatusStore openSignInStatus(String directory) {
    final file = JsonFile(p.join(directory, 'sign-in-status.json'), writeAttempts: 3);
    return SignInStatusStore(read: file.read, write: file.write);
  }

  /// The publish journal in [directory] as one process sees it. Every call
  /// is another owner; [owner] and [clock] let tests stand in for another
  /// isolate. [process]: see [PublishJournal.process]. Every read goes to the file, since other isolates write it
  /// too. A write that keeps failing gives up after a few tries: a run that
  /// is not on record is never recovered, which costs nothing else.
  static PublishJournal openPublishJournal(String directory, {String? owner, Clock? clock, String? process}) {
    final file = JsonFile(p.join(directory, 'publish-journal.json'), writeAttempts: 3);
    return PublishJournal(read: file.read, write: file.write, owner: owner, clock: clock, process: process);
  }

  void dispose() {
    accounts.dispose();
    posts.dispose();
    signInStatus.dispose();
    signInWarnings.dispose();
  }
}

/// One state of a file as [JsonFile.stamp] reports it: its last change time
/// and its size. A write by another process changes it.
typedef JsonFileStamp = ({DateTime modified, int size});

/// One JSON file with serialised atomic writes.
class JsonFile {
  JsonFile(this.path, {this.writeAttempts = 20});

  final String path;

  /// How often [write] tries before giving up (about 20 seconds in all).
  final int writeAttempts;
  Future<void> _chain = Future<void>.value();

  /// Antivirus, backup, sync and indexing tools can hold a file open for a
  /// moment; a read then fails with a sharing violation. Retry for about 20
  /// seconds before giving up, so a busy file is never mistaken for no data.
  Future<Object?> read() async {
    final f = File(path);
    for (var attempt = 0;; attempt++) {
      try {
        if (!await f.exists()) return null;
        final text = await f.readAsString();
        if (text.trim().isEmpty) return null;
        return jsonDecode(text);
      } on FileSystemException {
        if (attempt >= readAttempts - 1) rethrow;
        await Future<void>.delayed(Duration(milliseconds: math.min(2000, 100 * (attempt + 1))));
      }
    }
  }

  static const readAttempts = 20;

  /// The file's [JsonFileStamp], or null when there is no file. Reads no
  /// content, so it can be asked before every use of a cache.
  Future<JsonFileStamp?> stamp() async {
    final stat = await File(path).stat();
    if (stat.type == FileSystemEntityType.notFound) return null;
    return (modified: stat.modified, size: stat.size);
  }

  /// Writes are retried the same way: the temp file or the rename can hit
  /// the same sharing violation. Throws when the file stays locked, and the
  /// file on disk then still holds the previous content.
  Future<void> write(Object data) {
    final text = const JsonEncoder.withIndent('  ').convert(data);
    final next = _chain.then((_) async {
      final target = File(path);
      for (var attempt = 0;; attempt++) {
        try {
          await target.parent.create(recursive: true);
          final tmp = File('$path.tmp');
          await tmp.writeAsString(text, flush: true);
          await tmp.rename(target.path);
          return;
        } on FileSystemException {
          if (attempt >= writeAttempts - 1) rethrow;
          await Future<void>.delayed(Duration(milliseconds: math.min(2000, 100 * (attempt + 1))));
        }
      }
    });
    _chain = next.catchError((Object _) {});
    return next;
  }
}

/// Puts [previous] back under [id] (or removes [id] when there was nothing)
/// unless a later change replaced the entry meanwhile: the entry must still
/// be [ifStill], the value the failed change left there.
void _restore<T>(Map<String, T> cache, String id, T? previous, {required T? ifStill}) {
  if (!identical(cache[id], ifStill)) return;
  if (previous == null) {
    cache.remove(id);
  } else {
    cache[id] = previous;
  }
}

/// Runs [save] after a change to a repository cache; when the file cannot
/// be written, [undo] takes the change back so the cache never claims
/// something the file does not hold (a deleted post would otherwise come
/// back after a restart).
Future<void> _saveOrUndo(Future<void> Function() save, void Function() undo) async {
  try {
    await save();
  } on Object {
    undo();
    rethrow;
  }
}

/// A cache filled by the first read of a file. Callers that ask while that read
/// is under way wait for the same read and get the same object, so a change one
/// of them makes is never replaced by a second read that started before the
/// change was written. (`_cache ??= await read()` checks before the read and
/// assigns after it: a later first caller's older picture then won.) A read
/// that fails fails everyone waiting on it, and the next caller reads again.
class _LoadOnce<T extends Object> {
  _LoadOnce(this._read);

  final Future<T> Function() _read;
  T? _value;
  Future<T>? _reading;

  Future<T> call() async {
    final value = _value;
    if (value != null) return value;
    final reading = _reading ??= _read();
    try {
      final loaded = await reading;
      return _value ??= loaded;
    } finally {
      if (identical(_reading, reading)) _reading = null;
    }
  }
}

class JsonAccountRepository implements AccountRepository {
  JsonAccountRepository(this._file);

  final JsonFile _file;
  final _changes = StreamController<void>.broadcast();

  late final _load = _LoadOnce<Map<String, ConnectedAccount>>(() async => {
        for (final j in (await _file.read() as List? ?? const []))
          (j as Map)['id'] as String: ConnectedAccount.fromJson(Map<String, dynamic>.from(j)),
      });

  Future<void> _save() async {
    await _file.write((await _load()).values.map((a) => a.toJson()).toList());
    _changes.add(null);
  }

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<List<ConnectedAccount>> all() async => (await _load()).values.toList()..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  @override
  Future<ConnectedAccount?> get(String id) async => (await _load())[id];

  @override
  Future<void> upsert(ConnectedAccount account) async {
    final cache = await _load();
    final previous = cache[account.id];
    cache[account.id] = account;
    await _saveOrUndo(_save, () => _restore(cache, account.id, previous, ifStill: account));
  }

  @override
  Future<void> delete(String id) async {
    final cache = await _load();
    final removed = cache.remove(id);
    await _saveOrUndo(_save, () => _restore(cache, id, removed, ifStill: null));
  }

  void dispose() => _changes.close();
}

/// Posts are written by more than one process: on phones a background
/// isolate (Android WorkManager, an iOS background task) publishes due posts
/// while the app may be open, each with its own repository on posts.json.
/// So every use of the cache first compares the file's [JsonFileStamp] with
/// the one the cache was read or written at, and reads the file again when
/// another process changed it. A stale cache would otherwise be shown and
/// acted on, and written back over that process's results: a post it
/// published would look unposted again.
class JsonPostRepository implements PostRepository {
  JsonPostRepository(this._file);

  final JsonFile _file;
  Map<String, Post>? _cache;

  /// The file as [_cache] last read or wrote it.
  JsonFileStamp? _cacheStamp;

  /// True while a change is being written: the cache is then ahead of the
  /// file, and reads take it as it is.
  bool _writing = false;

  /// The last step in progress (see [_serially]).
  Future<void>? _tail;

  final _changes = StreamController<void>.broadcast();

  /// Runs [step] once the steps before it are done, so the cache is checked,
  /// changed and written one step at a time. Started by the first step, in
  /// the zone that makes it (a future made up front would belong to the
  /// zone that built the repository).
  Future<T> _serially<T>(Future<T> Function() step) {
    final previous = _tail;
    final next = previous == null ? step() : previous.then((_) => step());
    _tail = next.then((_) {}, onError: (Object _) {});
    return next;
  }

  /// The posts, read again from the file when another process changed it
  /// since the cache saw it, or in any case with [reread]. Only steps call
  /// it. NEFORUM never deletes posts.json, so a file that cannot be found
  /// leaves the cache as it is.
  Future<Map<String, Post>> _current({bool reread = false}) async {
    final stamp = await _file.stamp();
    final cache = _cache;
    final changed = stamp != _cacheStamp;
    if (cache != null && (stamp == null || (!reread && !changed))) return cache;
    final Object? data;
    try {
      data = await _file.read();
    } on FileSystemException {
      // Read only to be sure: the file's stamp says the cache is current.
      if (cache != null && !changed) return cache;
      rethrow;
    }
    final loaded = {
      for (final j in (data as List? ?? const []))
        (j as Map)['id'] as String: Post.fromJson(Map<String, dynamic>.from(j)),
    };
    _cache = loaded;
    _cacheStamp = stamp;
    // Whoever shows the posts (or syncs them) reads them again.
    if (cache != null && changed && !_changes.isClosed) _changes.add(null);
    return loaded;
  }

  /// The posts for a read: the cache as it is while a change is written.
  Future<Map<String, Post>> _load() {
    final cache = _cache;
    if (cache != null && _writing) return Future.value(cache);
    return _serially(_current);
  }

  /// Writes [cache], the changed cache, to the file.
  Future<void> _save(Map<String, Post> cache) async {
    _writing = true;
    try {
      await _file.write(cache.values.map((x) => x.toJson()).toList());
    } finally {
      _writing = false;
    }
    _cacheStamp = await _file.stamp();
    _changes.add(null);
  }

  @override
  Stream<void> get changes => _changes.stream;

  /// Reads the file again even when its stamp did not change (a file
  /// system that keeps coarse change times).
  @override
  Future<void> reload() => _serially(() async {
        await _current(reread: true);
      });

  @override
  Future<List<Post>> all() async => (await _load()).values.toList()..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  @override
  Future<Post?> get(String id) async => (await _load())[id];

  @override
  Future<void> upsert(Post post) => _serially(() async {
        final cache = await _current();
        final previous = cache[post.id];
        cache[post.id] = post;
        await _saveOrUndo(() => _save(cache), () => _restore(cache, post.id, previous, ifStill: post));
      });

  @override
  Future<void> delete(String id) => _serially(() async {
        final cache = await _current();
        final removed = cache.remove(id);
        await _saveOrUndo(() => _save(cache), () => _restore(cache, id, removed, ifStill: null));
      });

  @override
  Future<void> deleteAll(Iterable<String> ids) => _serially(() async {
        final cache = await _current();
        final removed = {
          for (final id in ids.toSet()) id: ?cache.remove(id),
        };
        if (removed.isEmpty) return;
        await _saveOrUndo(() => _save(cache), () {
          for (final MapEntry(:key, :value) in removed.entries) {
            _restore(cache, key, value, ifStill: null);
          }
        });
      });

  @override
  Future<List<Post>> due(DateTime now) async => (await _load())
      .values
      .where((x) => x.status == PostStatus.scheduled && x.scheduledAt != null && !x.scheduledAt!.isAfter(now))
      .toList()
    ..sort((a, b) => a.scheduledAt!.compareTo(b.scheduledAt!));

  void dispose() => _changes.close();
}

class JsonQuotaRepository implements QuotaRepository {
  JsonQuotaRepository(this._file);

  final JsonFile _file;

  late final _load = _LoadOnce<List<QuotaEvent>>(() async => [
        for (final j in (await _file.read() as List? ?? const [])) QuotaEvent.fromJson(Map<String, dynamic>.from(j as Map)),
      ]);

  Future<void> _save() async => _file.write((await _load()).map((e) => e.toJson()).toList());

  @override
  Future<void> record(QuotaEvent event) async {
    final cache = await _load();
    cache.add(event);
    await _saveOrUndo(_save, () => cache.remove(event));
  }

  @override
  Future<int> countSince(String accountId, String ruleId, DateTime since) async => (await _load())
      .where((e) => e.accountId == accountId && e.ruleId == ruleId && !e.at.isBefore(since))
      .fold<int>(0, (s, e) => s + e.count);

  @override
  Future<DateTime?> oldestSince(String accountId, String ruleId, DateTime since) async {
    DateTime? oldest;
    for (final e in await _load()) {
      if (e.accountId != accountId || e.ruleId != ruleId || e.at.isBefore(since)) continue;
      if (oldest == null || e.at.isBefore(oldest)) oldest = e.at;
    }
    return oldest;
  }

  @override
  Future<void> prune(DateTime before) async {
    (await _load()).removeWhere((e) => e.at.isBefore(before));
    await _save();
  }
}

/// Plain-JSON secrets. Fine for the CLI (the file lives in the user's config
/// directory); the app uses the OS keychain instead.
class JsonSecretStore extends SecretStore {
  JsonSecretStore(this._file);

  final JsonFile _file;

  late final _load = _LoadOnce<Map<String, Map<String, String>>>(() async => {
        for (final e in (await _file.read() as Map? ?? const {}).entries)
          e.key as String: Map<String, String>.from(e.value as Map),
      });

  @override
  Future<Map<String, String>?> read(String accountId) async {
    final s = (await _load())[accountId];
    return s == null ? null : Map.unmodifiable(s);
  }

  @override
  Future<void> write(String accountId, Map<String, String> secrets) async {
    final cache = await _load();
    final previous = cache[accountId];
    final next = Map.of(secrets);
    cache[accountId] = next;
    await _saveOrUndo(() => _file.write(cache), () => _restore(cache, accountId, previous, ifStill: next));
  }

  @override
  Future<void> delete(String accountId) async {
    final cache = await _load();
    final removed = cache.remove(accountId);
    await _saveOrUndo(() => _file.write(cache), () => _restore(cache, accountId, removed, ifStill: null));
  }
}
