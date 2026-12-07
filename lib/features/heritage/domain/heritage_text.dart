/// Heritage·Odii 응답의 소개 문구와 해설 대본을 화면에 보여 줄 수 있는 평문으로
/// 정리한다. 서버 문구에는 HTML 태그(`<br>`, `<p>` 등)와 엔티티(`&nbsp;` 등)가
/// 섞여 온다.
///
/// - `<br>`은 줄바꿈, 문단(`</p>`)은 빈 줄 하나로 바꾸고 나머지 태그는 지운다.
/// - 엔티티를 문자로 바꾼다. 원문에서 한 번만 풀어 이중 인코딩은 한 겹만 벗긴다.
/// - 글 중간의 공백 3칸 이상은 문단 구분(빈 줄)으로, 2칸은 한 칸으로 바꾼다.
/// - 줄 앞뒤 공백을 지우고 빈 줄은 최대 하나만 남긴다.
/// - 결과가 비어 있으면 null을 반환한다.
String? cleanHeritageText(String? raw) {
  if (raw == null) return null;

  var text = raw
      .replaceAll('\r\n', '\n')
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</p\s*>', caseSensitive: false), '\n\n')
      .replaceAll(RegExp(r'<[^>]*>'), '');

  text = _decodeEntities(text)
      // Odii 대본은 문단을 줄바꿈 없이 공백 3칸 이상으로 구분한다.
      .replaceAll(RegExp(r'(?<=\S)[ \t]{3,}(?=\S)'), '\n\n')
      .replaceAll(RegExp(r'[ \t]{2,}'), ' ');

  final lines = text.split('\n').map((line) => line.trim()).join('\n');
  final collapsed = lines.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
  return collapsed.isEmpty ? null : collapsed;
}

const _namedEntities = {
  'nbsp': ' ',
  'lt': '<',
  'gt': '>',
  'quot': '"',
  'apos': "'",
  'middot': '·',
  'amp': '&',
};

final _entityPattern = RegExp(r'&(?:#(x?)([0-9a-fA-F]+)|([a-zA-Z]+));');

/// 원문에서 엔티티를 한 번만 매칭해 푼다. 푼 결과(예: `&#38;amp;` → `&amp;`)를
/// 다시 풀지 않으므로 이중 인코딩(`&amp;lt;` → `&lt;`)도 한 겹만 벗겨진다.
String _decodeEntities(String text) {
  return text.replaceAllMapped(_entityPattern, (m) {
    final name = m[3];
    if (name != null) return _namedEntities[name] ?? m[0]!;
    final code = int.tryParse(m[2]!, radix: m[1]!.isEmpty ? 10 : 16);
    if (code == null || code > 0x10FFFF) return m[0]!;
    return String.fromCharCode(code);
  });
}
