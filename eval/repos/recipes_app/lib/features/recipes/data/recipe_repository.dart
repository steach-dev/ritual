import '../domain/recipe.dart';
import 'sample_recipes.dart';

/// Where recipes come from.
abstract interface class RecipeRepository {
  Future<List<Recipe>> all();

  Future<Recipe?> find(String id);
}

/// Recipes held in memory; [sampleRecipes] by default.
class InMemoryRecipeRepository implements RecipeRepository {
  const InMemoryRecipeRepository([this._recipes = sampleRecipes]);

  final List<Recipe> _recipes;

  @override
  Future<List<Recipe>> all() async => _recipes;

  @override
  Future<Recipe?> find(String id) async {
    for (final recipe in _recipes) {
      if (recipe.id == id) return recipe;
    }
    return null;
  }
}
