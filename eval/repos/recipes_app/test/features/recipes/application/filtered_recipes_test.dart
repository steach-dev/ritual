import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_app/features/favorites/application/favorites_notifier.dart';
import 'package:recipes_app/features/recipes/application/recipe_providers.dart';

import '../../../support/pump_screen.dart';

void main() {
  test('all recipes by default', () async {
    final container = recipeContainer();
    expect(await container.read(filteredRecipesProvider.future), hasLength(5));
  });

  test('query and tag narrow the list', () async {
    final container = recipeContainer();
    container.read(recipeFilterProvider.notifier)
      ..setQuery('a')
      ..setTag('sweet');
    final titles = [
      for (final recipe in await container.read(filteredRecipesProvider.future))
        recipe.title,
    ];
    expect(titles, ['Pancakes', 'Banana bread']);
  });

  test('favourites only', () async {
    final container = recipeContainer();
    container.read(favoritesProvider.notifier).toggle('r2');
    container.read(recipeFilterProvider.notifier).showFavoritesOnly(true);
    final ids = [
      for (final recipe in await container.read(filteredRecipesProvider.future))
        recipe.id,
    ];
    expect(ids, ['r2']);
  });

  test('recipeProvider finds by id', () async {
    final container = recipeContainer();
    expect(
      (await container.read(recipeProvider('r4').future))!.title,
      'Green curry',
    );
    expect(await container.read(recipeProvider('nope').future), isNull);
  });
}
