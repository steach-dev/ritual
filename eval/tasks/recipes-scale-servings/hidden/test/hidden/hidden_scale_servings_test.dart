import 'package:flutter_test/flutter_test.dart';

import 'package:recipes_app/features/recipes/presentation/recipe_detail_screen.dart';

import '../support/pump_screen.dart';

void main() {
  // Pancakes (r3) serve 4: 200 g flour, 300 ml milk, 2 eggs.
  testWidgets('more servings scales up', (tester) async {
    await pumpScreen(tester, const RecipeDetailScreen(id: 'r3'));
    await tester.tap(find.byTooltip('More servings'));
    await tester.pump();
    expect(find.text('Serves 5'), findsOneWidget);
    expect(find.text('250 g flour'), findsOneWidget);
    expect(find.text('2.5 eggs'), findsOneWidget);
  });

  testWidgets('fewer servings stops at 1', (tester) async {
    await pumpScreen(tester, const RecipeDetailScreen(id: 'r3'));
    for (var tap = 0; tap < 5; tap++) {
      await tester.tap(find.byTooltip('Fewer servings'));
      await tester.pump();
    }
    expect(find.text('Serves 1'), findsOneWidget);
    expect(find.text('75 ml milk'), findsOneWidget);
    expect(find.text('0.5 eggs'), findsOneWidget);
  });
}
