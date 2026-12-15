import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:duitku/main.dart';

void main() {
  testWidgets('App renders main title smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: OfflineEnvelopeBudgetApp()),
    );

    expect(find.text('DuitKu Envelope'), findsOneWidget);
  });
}
