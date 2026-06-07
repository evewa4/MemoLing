import 'package:flutter_test/flutter_test.dart';
import 'package:memoling/main.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    expect(find.text('记译 MemoLing'), findsOneWidget);
  });
}
