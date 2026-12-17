import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_app/features/recipes/presentation/recipe_detail_screen.dart';
import 'package:recipes_app/features/shopping_list/application/shopping_list_notifier.dart';

import '../../../support/pump_screen.dart';

void main() {
  testWidgets('shows servings, ingredients and steps', (tester) async {
    await pumpScreen(tester, const RecipeDetailScreen(id: 'r3'));
    expect(find.text('Serves 4'), findsOneWidget);
    expect(find.text('200 g flour'), findsOneWidget);
    expect(find.text('2 eggs'), findsOneWidget);
    expect(find.text('2. Fry thin pancakes.'), findsOneWidget);
  });

  testWidgets('unknown recipe', (tester) async {
    await pumpScreen(tester, const RecipeDetailScreen(id: 'nope'));
    expect(find.text('Recipe not found.'), findsOneWidget);
  });

  testWidgets('adds the ingredients to the shopping list', (tester) async {
    final container = await pumpScreen(
      tester,
      const RecipeDetailScreen(id: 'r3'),
    );
    await tester.tap(find.text('Add to shopping list'));
    await tester.pump();
    expect(container.read(shoppingListProvider), hasLength(3));
    expect(find.text('Added to shopping list'), findsOneWidget);
  });
}
