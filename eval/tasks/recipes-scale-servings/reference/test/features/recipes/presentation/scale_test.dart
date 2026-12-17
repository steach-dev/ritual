import 'package:flutter_test/flutter_test.dart';

import 'package:recipes_app/features/recipes/presentation/recipe_detail_screen.dart';

import '../../../support/pump_screen.dart';

void main() {
  testWidgets('more servings', (tester) async {
    await pumpScreen(tester, const RecipeDetailScreen(id: 'r1'));
    await tester.tap(find.byTooltip('More servings'));
    await tester.pump();
    expect(find.text('Serves 3'), findsOneWidget);
  });
}
