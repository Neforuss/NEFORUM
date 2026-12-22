import 'package:flutter/foundation.dart';
import 'package:neforum_core/neforum_core.dart' show MediaAttachment, MediaKind;

import 'caption_style.dart';

/// 1.5: the text one photo of a post carries, as the photo editor sets it:
/// the post's caption, words of its own, or none, and how they look. The look
/// stays when the words go, so they can come back in it.
///
/// Kept on the photo the user attached ([photoTextOf]), so it travels with it
/// through drafts, saved posts, duplicates and sync, and goes when the photo
/// is removed.
@immutable
class PhotoText {
  const PhotoText({this.style = const CaptionStyle(), this.caption = false, this.words = ''});

  /// Null for anything that is not the JSON of [toJson].
  static PhotoText? tryParse(Object? j) {
    if (j is! Map) return null;
    final style = j['style'], words = j['words'];
    return PhotoText(
      style: CaptionStyle.fromJson(style is Map ? Map<String, dynamic>.from(style) : null).copyWith(clearText: true),
      caption: j['caption'] == true,
      words: words is String ? words : '',
    );
  }

  /// Never holds words ([CaptionStyle.text]): those are [words].
  final CaptionStyle style;

  /// The post's caption goes on the photo, whatever [words] holds.
  final bool caption;

  /// The photo's own words, as typed.
  final String words;

  /// Something is written on the photo.
  bool get hasWords => caption || words.trim().isNotEmpty;

  PhotoText copyWith({CaptionStyle? style, bool? caption, String? words}) =>
      PhotoText(style: style ?? this.style, caption: caption ?? this.caption, words: words ?? this.words);

  Map<String, dynamic> toJson() => {
        'style': style.toJson(),
        if (caption) 'caption': true,
        if (words.isNotEmpty) 'words': words,
      };

  @override
  bool operator ==(Object other) => other is PhotoText && other.style == style && other.caption == caption && other.words == words;

  @override
  int get hashCode => Object.hash(style, caption, words);
}

/// Where a photo the user attached keeps its text, in
/// [MediaAttachment.renderParameters].
const String _key = 'photoText';

/// The text set for the photo [m] in the photo editor; null when there is
/// none (and for a copy: ask the photo it was made from).
PhotoText? photoTextOf(MediaAttachment m) => m.generated ? null : PhotoText.tryParse(m.renderParameters?[_key]);

/// [m] with [text] as its text, null for none.
MediaAttachment withPhotoText(MediaAttachment m, PhotoText? text) {
  final parameters = {...?m.renderParameters}..remove(_key);
  if (text != null) parameters[_key] = text.toJson();
  final json = m.toJson()..remove('renderParameters');
  return MediaAttachment.fromJson({...json, if (parameters.isNotEmpty) 'renderParameters': parameters});
}

/// The photo editor was used on the post with these [media]: each photo then
/// carries exactly its own [PhotoText], and the automatic caption on the first
/// photo no longer applies.
bool hasPhotoTexts(Iterable<MediaAttachment> media) => media.any((m) => photoTextOf(m) != null);

/// The photos of [media] text can be written on: still photos the user
/// attached, not GIFs, videos or NEFORUM's own pictures.
List<MediaAttachment> editablePhotos(Iterable<MediaAttachment> media) => [
      for (final m in media)
        if (!m.generated && m.kind == MediaKind.image) m,
    ];
