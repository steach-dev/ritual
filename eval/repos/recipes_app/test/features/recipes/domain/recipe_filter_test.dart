import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_app/features/recipes/data/sample_recipes.dart';
import 'package:recipes_app/features/recipes/domain/recipe_filter.dart';

void main() {
  final shakshuka = sampleRecipes.first;

  test('query matches the title in any case', () {
    expect(
      const RecipeFilter(query: ' SHAK').matches(shakshuka, favorites: {}),
      isTrue,
    );
    expect(
      const RecipeFilter(query: 'soup').matches(shakshuka, favorites: {}),
      isFalse,
    );
  });

  test('tag', () {
    expect(
      const RecipeFilter(tag: 'breakfast').matches(shakshuka, favorites: {}),
      isTrue,
    );
    expect(
      const RecipeFilter(tag: 'dinner').matches(shakshuka, favorites: {}),
      isFalse,
    );
  });

  test('favourites only', () {
    const filter = RecipeFilter(favoritesOnly: true);
    expect(filter.matches(shakshuka, favorites: {}), isFalse);
    expect(filter.matches(shakshuka, favorites: {'r1'}), isTrue);
  });
}
