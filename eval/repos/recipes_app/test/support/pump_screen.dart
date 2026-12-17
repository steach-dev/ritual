import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:recipes_app/features/recipes/application/recipe_providers.dart';
import 'package:recipes_app/features/recipes/data/recipe_repository.dart';
import 'package:recipes_app/features/recipes/data/sample_recipes.dart';
import 'package:recipes_app/features/recipes/domain/recipe.dart';

/// A container whose repository holds [recipes]; disposed after the test.
ProviderContainer recipeContainer([List<Recipe> recipes = sampleRecipes]) {
  final container = ProviderContainer(
    overrides: [
      recipeRepositoryProvider.overrideWithValue(
        InMemoryRecipeRepository(recipes),
      ),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

/// Pumps [screen] on a phone [width] px wide over [recipes]; returns the container.
Future<ProviderContainer> pumpScreen(
  WidgetTester tester,
  Widget screen, {
  List<Recipe> recipes = sampleRecipes,
  double width = 400,
}) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = recipeContainer(recipes);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(home: screen),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}
