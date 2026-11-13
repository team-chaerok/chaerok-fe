import 'package:chaerok/features/heritage/domain/heritage_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('null이나 공백뿐인 값은 null이다', () {
    expect(cleanHeritageText(null), isNull);
    expect(cleanHeritageText('  \n '), isNull);
    expect(cleanHeritageText('<br><p></p>'), isNull);
  });

  test('br은 줄바꿈으로, 나머지 태그는 지운다', () {
    expect(
      cleanHeritageText('<p>공산성은<br/>백제의 <b>왕성</b>입니다.</p>'),
      '공산성은\n백제의 왕성입니다.',
    );
  });

  test('문단 사이는 빈 줄 하나만 남긴다', () {
    expect(
      cleanHeritageText('<p>첫 문단</p><p>둘째 문단</p>\n\n\n\n셋째'),
      '첫 문단\n\n둘째 문단\n\n셋째',
    );
  });

  test('HTML 엔티티를 문자로 바꾼다', () {
    expect(
      cleanHeritageText(
        'A&nbsp;&amp;&nbsp;B &lt;사적&gt; &quot;웅진&quot; &#39;백제&#39; &#8231;',
      ),
      'A & B <사적> "웅진" \'백제\' ‧',
    );
  });

  test('&amp;lt;처럼 이중 인코딩된 값은 한 번만 푼다', () {
    expect(cleanHeritageText('&amp;lt;b&amp;gt;'), '&lt;b&gt;');
  });

  test('줄 앞뒤 공백과 CRLF를 정리한다', () {
    expect(cleanHeritageText('  첫 줄  \r\n   둘째 줄 '), '첫 줄\n둘째 줄');
  });
}
