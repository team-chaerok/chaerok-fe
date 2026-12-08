import 'package:chaerok/shared/widgets/chaerok_heritage_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('역사·유적 문구와 아이콘을 보여 준다', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: ChaerokHeritageBadge())),
    );

    expect(find.text('역사·유적'), findsOneWidget);
    expect(find.byIcon(Icons.account_balance), findsOneWidget);
  });
}
