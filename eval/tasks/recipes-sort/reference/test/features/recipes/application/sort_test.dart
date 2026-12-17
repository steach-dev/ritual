import 'package:flutter_test/flutter_test.dart';

import 'package:recipes_app/features/recipes/application/recipe_providers.dart';
import 'package:recipes_app/features/recipes/domain/recipe_sort.dart';

import '../../../support/pump_screen.dart';

void main() {
  test('quickest', () async {
    final container = recipeContainer();
    container.read(recipeFilterProvider.notifier).sortBy(RecipeSort.quickest);
    expect(
      (await container.read(filteredRecipesProvider.future)).first.title,
      'Pancakes',
    );
  });
}
