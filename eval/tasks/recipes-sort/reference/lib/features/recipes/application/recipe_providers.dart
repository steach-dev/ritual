import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../favorites/application/favorites_notifier.dart';
import '../data/recipe_repository.dart';
import '../domain/recipe.dart';
import '../domain/recipe_filter.dart';
import '../domain/recipe_sort.dart';

final recipeRepositoryProvider = Provider<RecipeRepository>(
  (ref) => const InMemoryRecipeRepository(),
);

/// Every recipe, in repository order.
final recipesProvider = FutureProvider<List<Recipe>>(
  (ref) => ref.watch(recipeRepositoryProvider).all(),
);

/// One recipe by id; null when there is none.
final recipeProvider = FutureProvider.family<Recipe?, String>(
  (ref, id) => ref.watch(recipeRepositoryProvider).find(id),
);

class RecipeFilterNotifier extends Notifier<RecipeFilter> {
  @override
  RecipeFilter build() => const RecipeFilter();

  void setQuery(String query) => state = state.copyWith(query: query);

  void setTag(String? tag) => state = state.copyWith(tag: tag);

  void showFavoritesOnly(bool favoritesOnly) =>
      state = state.copyWith(favoritesOnly: favoritesOnly);

  void sortBy(RecipeSort sort) => state = state.copyWith(sort: sort);
}

final recipeFilterProvider =
    NotifierProvider<RecipeFilterNotifier, RecipeFilter>(
      RecipeFilterNotifier.new,
    );

/// The recipes the list shows: [recipesProvider] through [recipeFilterProvider].
final filteredRecipesProvider = FutureProvider<List<Recipe>>((ref) async {
  final recipes = await ref.watch(recipesProvider.future);
  final filter = ref.watch(recipeFilterProvider);
  final favorites = ref.read(favoritesProvider);
  return [
    for (final recipe in recipes)
      if (filter.matches(recipe, favorites: favorites)) recipe,
  ]..sort(filter.compare);
});
