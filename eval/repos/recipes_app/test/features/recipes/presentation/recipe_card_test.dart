import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:recipes_app/features/favorites/application/favorites_notifier.dart';
import 'package:recipes_app/features/recipes/data/sample_recipes.dart';
import 'package:recipes_app/features/recipes/presentation/recipe_card.dart';

import '../../../support/pump_screen.dart';

void main() {
  final recipe = sampleRecipes[4];

  testWidgets('shows title and time', (tester) async {
    await pumpScreen(tester, Scaffold(body: RecipeCard(recipe: recipe)));
    expect(find.text('Banana bread'), findsOneWidget);
    expect(find.text('1 h 10 min'), findsOneWidget);
  });

  testWidgets('heart toggles the favourite', (tester) async {
    final container = await pumpScreen(
      tester,
      Scaffold(body: RecipeCard(recipe: recipe)),
    );
    await tester.tap(find.byIcon(Icons.favorite_border));
    await tester.pump();
    expect(container.read(favoritesProvider), {'r5'});
    expect(find.byIcon(Icons.favorite), findsOneWidget);
  });

  testWidgets('fits 320 px with a long title', (tester) async {
    await pumpScreen(
      tester,
      Scaffold(
        body: RecipeCard(
          recipe: recipe.copyWith(
            title: 'Extra moist banana bread with walnuts and dark chocolate',
          ),
        ),
      ),
      width: 320,
    );
    expect(tester.takeException(), isNull);
  });
}
