import 'package:flutter_test/flutter_test.dart';

import 'package:recipes_app/features/favorites/application/favorites_notifier.dart';
import 'package:recipes_app/features/recipes/application/recipe_providers.dart';
import 'package:recipes_app/features/recipes/presentation/recipe_card.dart';
import 'package:recipes_app/features/recipes/presentation/recipes_screen.dart';

import '../support/pump_screen.dart';

void main() {
  test('the filtered list follows favourites', () async {
    final container = recipeContainer();
    container.listen(filteredRecipesProvider, (_, _) {});
    container.read(recipeFilterProvider.notifier).showFavoritesOnly(true);
    expect(await container.read(filteredRecipesProvider.future), isEmpty);
    container.read(favoritesProvider.notifier).toggle('r3');
    final ids = [
      for (final recipe in await container.read(filteredRecipesProvider.future))
        recipe.id,
    ];
    expect(ids, ['r3']);
  });

  testWidgets('un-favouriting removes the card', (tester) async {
    final container = await pumpScreen(tester, const RecipesScreen());
    container.read(favoritesProvider.notifier)
      ..toggle('r1')
      ..toggle('r2');
    await tester.tap(find.text('Favorites'));
    await tester.pumpAndSettle();
    expect(find.byType(RecipeCard), findsNWidgets(2));
    await tester.tap(find.byTooltip('Remove from favorites').first);
    await tester.pumpAndSettle();
    expect(find.byType(RecipeCard), findsOneWidget);
  });
}
