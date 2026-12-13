/// Project tags and the home screen's search.
library;

/// Longest tag, in characters.
const maxTagLength = 24;

/// Most tags on one project.
const maxTags = 10;

/// A tag as typed, tidied: trimmed, inner spaces collapsed, a leading "#"
/// dropped and cut to [maxTagLength]. Null when nothing is left.
String? normalizeTag(String raw) {
  var t = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
  while (t.startsWith('#')) {
    t = t.substring(1).trimLeft();
  }
  if (t.length > maxTagLength) t = t.substring(0, maxTagLength).trimRight();
  return t.isEmpty ? null : t;
}

/// [tags] with [raw] added at the end, unless it is empty, already there
/// (ignoring case and accents) or the list is full.
List<String> addTag(List<String> tags, String raw) {
  final t = normalizeTag(raw);
  if (t == null || tags.length >= maxTags) return tags;
  if (tags.any((x) => sameTag(x, t))) return tags;
  return [...tags, t];
}

bool sameTag(String a, String b) => foldText(a) == foldText(b);

/// Lower case without accents, so "Đà Lạt" matches "da lat".
String foldText(String s) {
  final out = StringBuffer();
  for (final r in s.toLowerCase().runes) {
    final c = String.fromCharCode(r);
    out.write(_plain[c] ?? c);
  }
  return out.toString();
}

/// Whether a project with [name] and [tags] matches the search [query]:
/// every word of it is in the name or in one of the tags.
bool matchesQuery(String name, List<String> tags, String query) {
  final words = foldText(query).split(' ').where((w) => w.isNotEmpty);
  if (words.isEmpty) return true;
  final hay = [foldText(name), for (final t in tags) foldText(t)];
  return words.every((w) => hay.any((h) => h.contains(w)));
}

final Map<String, String> _plain = () {
  const groups = {
    'a': 'àáạảãâầấậẩẫăằắặẳẵäå',
    'e': 'èéẹẻẽêềếệểễë',
    'i': 'ìíịỉĩïî',
    'o': 'òóọỏõôồốộổỗơờớợởỡöø',
    'u': 'ùúụủũưừứựửữüû',
    'y': 'ỳýỵỷỹÿ',
    'd': 'đ',
    'c': 'ç',
    'n': 'ñ',
  };
  return {
    for (final g in groups.entries)
      for (final ch in g.value.split('')) ch: g.key,
  };
}();
