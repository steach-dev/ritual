import 'package:flutter_test/flutter_test.dart';

import 'package:recipes_app/features/recipes/application/recipe_providers.dart';
import 'package:recipes_app/features/recipes/domain/recipe.dart';
import 'package:recipes_app/features/recipes/domain/recipe_sort.dart';
import 'package:recipes_app/features/recipes/presentation/recipe_card.dart';
import 'package:recipes_app/features/recipes/presentation/recipes_screen.dart';

import '../support/pump_screen.dart';

void main() {
  const recipes = [
    Recipe(id: 'a', title: 'stew', minutes: 90, servings: 4),
    Recipe(id: 'b', title: 'Apple pie', minutes: 60, servings: 6),
    Recipe(id: 'c', title: 'Omelette', minutes: 10, servings: 1),
    Recipe(id: 'd', title: 'Crepes', minutes: 60, servings: 4),
  ];

  Future<List<String>> titles(RecipeSort? sort) async {
    final container = recipeContainer(recipes);
    if (sort != null)
      container.read(recipeFilterProvider.notifier).sortBy(sort);
    return [
      for (final recipe in await container.read(filteredRecipesProvider.future))
        recipe.title,
    ];
  }

  test('by name by default, ignoring case', () async {
    expect(await titles(null), ['Apple pie', 'Crepes', 'Omelette', 'stew']);
  });

  test('quickest first, ties by title', () async {
    expect(await titles(RecipeSort.quickest), [
      'Omelette',
      'Apple pie',
      'Crepes',
      'stew',
    ]);
  });

  testWidgets('the Sort menu', (tester) async {
    await pumpScreen(tester, const RecipesScreen(), recipes: recipes);
    await tester.tap(find.byTooltip('Sort'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quickest'));
    await tester.pumpAndSettle();
    final first = tester.widget<RecipeCard>(find.byType(RecipeCard).first);
    expect(first.recipe.title, 'Omelette');
  });
}
