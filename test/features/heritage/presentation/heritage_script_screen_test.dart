import 'package:chaerok/features/heritage/presentation/heritage_script_screen.dart';
import 'package:chaerok/features/heritage/presentation/widgets/heritage_guide_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('제목·출처와 문단별 대본을 보여 준다', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: HeritageScriptScreen(
          args: HeritageScriptArgs(
            title: '공산성, 웅진 백제의 시간',
            subtitle: 'Odii 오디오 가이드 해설 대본',
            script: '첫 문단입니다.\n\n둘째 문단입니다.',
          ),
        ),
      ),
    );

    expect(find.text('해설 글로 읽기'), findsOneWidget);
    expect(find.text('공산성, 웅진 백제의 시간'), findsOneWidget);
    expect(find.text('Odii 오디오 가이드 해설 대본'), findsOneWidget);
    expect(find.text('첫 문단입니다.'), findsOneWidget);
    expect(find.text('둘째 문단입니다.'), findsOneWidget);
  });
}
