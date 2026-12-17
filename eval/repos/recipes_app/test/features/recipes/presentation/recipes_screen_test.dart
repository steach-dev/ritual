import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:recipes_app/features/recipes/presentation/recipe_card.dart';
import 'package:recipes_app/features/recipes/presentation/recipes_screen.dart';

import '../../../support/pump_screen.dart';

void main() {
  testWidgets('lists every recipe', (tester) async {
    await pumpScreen(tester, const RecipesScreen());
    expect(find.byType(RecipeCard), findsNWidgets(5));
  });

  testWidgets('search narrows the list', (tester) async {
    await pumpScreen(tester, const RecipesScreen());
    await tester.enterText(find.byType(TextField), 'curry');
    await tester.pumpAndSettle();
    expect(find.byType(RecipeCard), findsOneWidget);
  });

  testWidgets('nothing matches', (tester) async {
    await pumpScreen(tester, const RecipesScreen());
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No recipes match.'), findsOneWidget);
  });

  testWidgets('favourites chip', (tester) async {
    await pumpScreen(tester, const RecipesScreen());
    await tester.tap(find.byTooltip('Add to favorites').first);
    await tester.tap(find.text('Favorites'));
    await tester.pumpAndSettle();
    expect(find.byType(RecipeCard), findsOneWidget);
  });
}
