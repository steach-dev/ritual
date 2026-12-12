import 'package:material_ui/material_ui.dart';

import '../../../core/format/quantity.dart';
import '../domain/ingredient.dart';

/// `200 g flour`, `2 eggs`.
String ingredientLabel(Ingredient ingredient) => [
  formatQuantity(ingredient.quantity),
  if (ingredient.unit.isNotEmpty) ingredient.unit,
  ingredient.name,
].join(' ');

class IngredientRow extends StatelessWidget {
  const IngredientRow({super.key, required this.ingredient});

  final Ingredient ingredient;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        const Icon(Icons.circle, size: 6),
        const SizedBox(width: 8),
        Expanded(child: Text(ingredientLabel(ingredient))),
      ],
    ),
  );
}
