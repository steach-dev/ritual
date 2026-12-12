import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_app/app.dart';

void main() {
  testWidgets('a card opens its recipe', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: App()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lentil soup'));
    await tester.pumpAndSettle();
    expect(find.text('250 g red lentils'), findsOneWidget);
  });
}
