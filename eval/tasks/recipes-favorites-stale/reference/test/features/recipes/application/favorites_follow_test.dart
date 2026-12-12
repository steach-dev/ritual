import 'package:flutter_test/flutter_test.dart';

import 'package:recipes_app/features/favorites/application/favorites_notifier.dart';
import 'package:recipes_app/features/recipes/application/recipe_providers.dart';

import '../../../support/pump_screen.dart';

void main() {
  test('follows favourites', () async {
    final container = recipeContainer();
    container.listen(filteredRecipesProvider, (_, _) {});
    container.read(recipeFilterProvider.notifier).showFavoritesOnly(true);
    await container.read(filteredRecipesProvider.future);
    container.read(favoritesProvider.notifier).toggle('r1');
    expect(await container.read(filteredRecipesProvider.future), hasLength(1));
  });
}
