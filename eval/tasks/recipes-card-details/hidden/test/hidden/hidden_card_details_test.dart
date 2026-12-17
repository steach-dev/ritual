import 'package:flutter_test/flutter_test.dart';

import 'package:material_ui/material_ui.dart';
import 'package:recipes_app/features/recipes/data/sample_recipes.dart';
import 'package:recipes_app/features/recipes/presentation/recipe_card.dart';

import '../support/pump_screen.dart';

void main() {
  final recipe = sampleRecipes[0].copyWith(
    title: 'Shakshuka with feta, herbs and a lot of crusty bread',
    servings: 4,
    tags: ['breakfast', 'vegetarian', 'gluten-free', 'one-pan'],
  );

  Future<void> pumpCard(WidgetTester tester) => pumpScreen(
    tester,
    Scaffold(
      body: ListView(children: [RecipeCard(recipe: recipe)]),
    ),
    width: 320,
  );

  testWidgets('servings', (tester) async {
    await pumpCard(tester);
    expect(find.text('4 servings'), findsOneWidget);
  });

  testWidgets('a chip per tag', (tester) async {
    await pumpCard(tester);
    for (final tag in recipe.tags) {
      expect(find.widgetWithText(Chip, tag), findsOneWidget, reason: tag);
    }
  });

  testWidgets('no overflow at 320 px', (tester) async {
    await pumpCard(tester);
    expect(tester.takeException(), isNull);
  });
}
