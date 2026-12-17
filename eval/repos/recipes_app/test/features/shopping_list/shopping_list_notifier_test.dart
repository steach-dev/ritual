import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_app/features/recipes/domain/ingredient.dart';
import 'package:recipes_app/features/shopping_list/application/shopping_list_notifier.dart';
import 'package:recipes_app/features/shopping_list/domain/shopping_item.dart';

void main() {
  late ProviderContainer container;
  setUp(() {
    container = ProviderContainer();
    addTearDown(container.dispose);
  });

  test('adding the same ingredient adds up quantities', () {
    container.read(shoppingListProvider.notifier)
      ..addAll(const [
        Ingredient(name: 'flour', quantity: 200, unit: 'g'),
        Ingredient(name: 'eggs', quantity: 2),
      ])
      ..addAll(const [
        Ingredient(name: 'flour', quantity: 250, unit: 'g'),
        Ingredient(name: 'flour', quantity: 1, unit: 'kg'),
      ]);
    expect(container.read(shoppingListProvider), const [
      ShoppingItem(name: 'flour', quantity: 450, unit: 'g'),
      ShoppingItem(name: 'eggs', quantity: 2),
      ShoppingItem(name: 'flour', quantity: 1, unit: 'kg'),
    ]);
  });

  test('remove and clear', () {
    final notifier = container.read(shoppingListProvider.notifier)
      ..addAll(const [
        Ingredient(name: 'eggs', quantity: 2),
        Ingredient(name: 'milk', quantity: 1, unit: 'l'),
      ])
      ..remove(const ShoppingItem(name: 'eggs', quantity: 2));
    expect(container.read(shoppingListProvider).single.name, 'milk');
    notifier.clear();
    expect(container.read(shoppingListProvider), isEmpty);
  });
}
