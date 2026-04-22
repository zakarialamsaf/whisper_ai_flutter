import 'package:flutter_test/flutter_test.dart';
import 'package:whisper_ai_flutter/main.dart';

void main() {
  testWidgets('App renders', (WidgetTester tester) async {
    await tester.pumpWidget(const WhisperAIApp());
    expect(find.text('WhisperAI'), findsWidgets);
  });
}
