import 'package:flutter_test/flutter_test.dart';

import 'package:recipes_app/features/recipes/domain/ingredient.dart';
import 'package:recipes_app/features/shopping_list/application/shopping_list_notifier.dart';

import '../../support/pump_screen.dart';

void main() {
  test('toggle', () {
    final container = recipeContainer();
    final notifier = container.read(shoppingListProvider.notifier)
      ..addAll(const [Ingredient(name: 'eggs', quantity: 2)]);
    notifier.toggle(container.read(shoppingListProvider).single);
    expect(container.read(shoppingListProvider).single.checked, isTrue);
  });
}
