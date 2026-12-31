import 'package:flutter/widgets.dart' show StringCharacters;

final _nameAnnotations = RegExp(r'\[[^\]]*\]|\([^)]*\)');
final _nameWhitespace = RegExp(r'\s+');
final _nameEdgePunctuation = RegExp(r'''^["'“”‘’]+|[."'“”‘’]+$''');
final _nameWord = RegExp(
  r"^\p{L}[\p{L}\p{M}]*(?:['’‐‑-]\p{L}[\p{L}\p{M}]*)*$",
  unicode: true,
);

Iterable<String> _nameWords(String? name) => (name ?? '')
    .replaceAll(_nameAnnotations, ' ')
    .split(_nameWhitespace)
    .map((word) => word.replaceAll(_nameEdgePunctuation, ''))
    .where(_nameWord.hasMatch);

String? displayFirstName(String? name) => _nameWords(name).firstOrNull;

String displayInitials(String? name) {
  final initials = _nameWords(name)
      .take(2)
      .map(
        (word) => word.characters.first
            .replaceFirst('ß', 'ẞ')
            .toUpperCase()
            .characters
            .first,
      )
      .join();
  return initials.isEmpty ? '?' : initials;
}
