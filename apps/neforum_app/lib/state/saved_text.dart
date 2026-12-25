/// Phrases, links and hashtag groups the person keeps for the composer.
library;

/// What a saved item inserts.
enum SavedTextKind { phrase, link, hashtags }

/// One named snippet. [text] is the real words, never a placeholder.
class SavedText {
  const SavedText({required this.id, required this.name, required this.text, required this.kind});

  final String id;
  final String name;
  final String text;
  final SavedTextKind kind;

  Map<String, Object?> toJson() => {'id': id, 'name': name, 'text': text, 'kind': kind.name};

  SavedText copyWith({String? name, String? text, SavedTextKind? kind}) =>
      SavedText(id: id, name: name ?? this.name, text: text ?? this.text, kind: kind ?? this.kind);

  /// A stored item that can be used, or null.
  static SavedText? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final name = raw['name'];
    final text = raw['text'];
    final kind = SavedTextKind.values.asNameMap()[raw['kind']];
    if (id is! String || id.isEmpty || name is! String || text is! String || kind == null) return null;
    final n = name.trim();
    if (n.isEmpty || text.isEmpty) return null;
    return SavedText(id: id, name: n, text: text, kind: kind);
  }
}

/// Settings JSON: a missing or broken list is empty, so a 1.4.4 file still loads.
List<SavedText> savedTextFromJson(Object? raw) {
  if (raw is! List) return const [];
  return [for (final e in raw) ?SavedText.tryParse(e)];
}

/// Tags from [raw], without `#`, spaces or duplicates (case-insensitive), as
/// the Hashtags tool stores them.
List<String> parseHashtagGroup(String raw) {
  final out = <String>[];
  for (final part in raw.split(RegExp(r'[\s,]+'))) {
    final t = part.replaceFirst(RegExp(r'^#+'), '').trim();
    if (t.isEmpty) continue;
    if (out.any((x) => x.toLowerCase() == t.toLowerCase())) continue;
    out.add(t);
  }
  return out;
}

/// [current] plus tags from [group], without duplicates.
List<String> mergeHashtags(List<String> current, String group) {
  final out = [...current];
  for (final t in parseHashtagGroup(group)) {
    if (out.any((x) => x.toLowerCase() == t.toLowerCase())) continue;
    out.add(t);
  }
  return out;
}
