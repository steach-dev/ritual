import 'package:flutter_test/flutter_test.dart';

import 'package:material_ui/material_ui.dart';
import 'package:recipes_app/features/recipes/domain/ingredient.dart';
import 'package:recipes_app/features/shopping_list/application/shopping_list_notifier.dart';
import 'package:recipes_app/features/shopping_list/presentation/shopping_list_screen.dart';

import '../support/pump_screen.dart';

void main() {
  const ingredients = [
    Ingredient(name: 'eggs', quantity: 2),
    Ingredient(name: 'milk', quantity: 1, unit: 'l'),
  ];

  test('toggle and clearChecked', () {
    final container = recipeContainer();
    final notifier = container.read(shoppingListProvider.notifier)
      ..addAll(ingredients);
    expect(container.read(shoppingListProvider).first.checked, isFalse);
    notifier.toggle(container.read(shoppingListProvider).first);
    expect(container.read(shoppingListProvider).first.checked, isTrue);
    notifier.clearChecked();
    expect(
      [for (final item in container.read(shoppingListProvider)) item.name],
      ['milk'],
    );
  });

  testWidgets('checkbox and Clear checked', (tester) async {
    final container = await pumpScreen(tester, const ShoppingListScreen());
    container.read(shoppingListProvider.notifier).addAll(ingredients);
    await tester.pump();
    await tester.tap(find.byType(Checkbox).last);
    await tester.pump();
    expect(container.read(shoppingListProvider).last.checked, isTrue);
    await tester.tap(find.byTooltip('Clear checked'));
    await tester.pump();
    expect(find.text('milk'), findsNothing);
    expect(find.text('eggs'), findsOneWidget);
  });
}
