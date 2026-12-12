import 'package:flutter_test/flutter_test.dart';

import 'package:material_ui/material_ui.dart';
import 'package:recipes_app/features/recipes/data/sample_recipes.dart';
import 'package:recipes_app/features/recipes/presentation/recipe_card.dart';

import '../../../support/pump_screen.dart';

void main() {
  testWidgets('servings', (tester) async {
    await pumpScreen(
      tester,
      Scaffold(body: RecipeCard(recipe: sampleRecipes[1])),
      width: 320,
    );
    expect(find.text('4 servings'), findsOneWidget);
  });
}
