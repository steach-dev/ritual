import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../recipes/domain/ingredient.dart';
import '../domain/shopping_item.dart';

/// The shopping list. Adding an ingredient already listed (same name and unit) adds up the
/// quantities.
class ShoppingListNotifier extends Notifier<List<ShoppingItem>> {
  @override
  List<ShoppingItem> build() => const [];

  void addAll(Iterable<Ingredient> ingredients) {
    final items = [...state];
    for (final ingredient in ingredients) {
      final index = items.indexWhere(
        (item) => item.name == ingredient.name && item.unit == ingredient.unit,
      );
      if (index < 0) {
        items.add(
          ShoppingItem(
            name: ingredient.name,
            quantity: ingredient.quantity,
            unit: ingredient.unit,
          ),
        );
      } else {
        items[index] = items[index].copyWith(
          quantity: items[index].quantity + ingredient.quantity,
        );
      }
    }
    state = items;
  }

  void remove(ShoppingItem item) => state = [
    for (final other in state)
      if (other != item) other,
  ];

  void clear() => state = const [];

  /// Ticks [item] if it was not, unticks it if it was.
  void toggle(ShoppingItem item) => state = [
    for (final other in state)
      other == item ? other.copyWith(checked: !other.checked) : other,
  ];

  /// Removes the ticked items.
  void clearChecked() => state = [
    for (final item in state)
      if (!item.checked) item,
  ];
}

final shoppingListProvider =
    NotifierProvider<ShoppingListNotifier, List<ShoppingItem>>(
      ShoppingListNotifier.new,
    );
