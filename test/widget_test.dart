import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymate/main.dart';

void main() {
  testWidgets('StudyMate renders its app shell', (tester) async {
    await tester.pumpWidget(const StudyMateApp(home: Placeholder()));

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.title, 'StudyMate');
    expect(find.byType(Placeholder), findsOneWidget);
  });
}
