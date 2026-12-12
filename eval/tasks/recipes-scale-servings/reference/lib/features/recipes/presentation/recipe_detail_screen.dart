import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format/quantity.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_view.dart';
import '../../shopping_list/application/shopping_list_notifier.dart';
import '../application/recipe_providers.dart';
import '../domain/recipe.dart';
import 'ingredient_row.dart';

class RecipeDetailScreen extends ConsumerWidget {
  const RecipeDetailScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(recipeProvider(id))
      .when(
        data: (recipe) => recipe == null
            ? Scaffold(
                appBar: AppBar(),
                body: const EmptyState(message: 'Recipe not found.'),
              )
            : _RecipeDetail(recipe: recipe),
        error: (error, _) => Scaffold(body: ErrorView(error: error)),
        loading: () =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
      );
}

class _RecipeDetail extends ConsumerStatefulWidget {
  const _RecipeDetail({required this.recipe});

  final Recipe recipe;

  @override
  ConsumerState<_RecipeDetail> createState() => _RecipeDetailState();
}

class _RecipeDetailState extends ConsumerState<_RecipeDetail> {
  late int _servings = widget.recipe.servings;

  @override
  Widget build(BuildContext context) {
    final recipe = widget.recipe;
    final ingredients = [
      for (final ingredient in recipe.ingredients)
        ingredient.scaled(_servings / recipe.servings),
    ];
    final heading = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(title: Text(recipe.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Text('Serves $_servings'),
              IconButton(
                tooltip: 'Fewer servings',
                icon: const Icon(Icons.remove),
                onPressed: _servings > 1
                    ? () => setState(() => _servings--)
                    : null,
              ),
              IconButton(
                tooltip: 'More servings',
                icon: const Icon(Icons.add),
                onPressed: () => setState(() => _servings++),
              ),
            ],
          ),
          Text(formatMinutes(recipe.minutes)),
          const SizedBox(height: 16),
          Text('Ingredients', style: heading),
          for (final ingredient in ingredients)
            IngredientRow(ingredient: ingredient),
          const SizedBox(height: 16),
          Text('Steps', style: heading),
          for (final (index, step) in recipe.steps.indexed)
            Text('${index + 1}. $step'),
          const SizedBox(height: 16),
          FilledButton.icon(
            icon: const Icon(Icons.add_shopping_cart),
            label: const Text('Add to shopping list'),
            onPressed: () {
              ref.read(shoppingListProvider.notifier).addAll(ingredients);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Added to shopping list')),
              );
            },
          ),
        ],
      ),
    );
  }
}
