import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_app/features/recipes/data/sample_recipes.dart';
import 'package:recipes_app/features/shopping_list/application/shopping_list_notifier.dart';
import 'package:recipes_app/features/shopping_list/presentation/shopping_list_screen.dart';

import '../../support/pump_screen.dart';

void main() {
  testWidgets('empty', (tester) async {
    await pumpScreen(tester, const ShoppingListScreen());
    expect(find.text('Nothing to buy.'), findsOneWidget);
  });

  testWidgets('lists and removes items', (tester) async {
    final container = await pumpScreen(tester, const ShoppingListScreen());
    container
        .read(shoppingListProvider.notifier)
        .addAll(sampleRecipes[1].ingredients);
    await tester.pump();
    expect(find.text('1.5 l'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove').first);
    await tester.pump();
    expect(find.text('red lentils'), findsNothing);
  });
}
