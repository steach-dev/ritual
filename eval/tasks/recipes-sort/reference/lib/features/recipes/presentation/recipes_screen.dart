import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_view.dart';
import '../application/recipe_providers.dart';
import '../domain/recipe_sort.dart';
import 'filter_bar.dart';
import 'recipe_card.dart';

class RecipesScreen extends ConsumerWidget {
  const RecipesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recipes = ref.watch(filteredRecipesProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recipes'),
        actions: [
          PopupMenuButton<RecipeSort>(
            tooltip: 'Sort',
            icon: const Icon(Icons.sort),
            initialValue: ref.watch(recipeFilterProvider).sort,
            onSelected: ref.read(recipeFilterProvider.notifier).sortBy,
            itemBuilder: (_) => [
              for (final sort in RecipeSort.values)
                PopupMenuItem(value: sort, child: Text(sort.label)),
            ],
          ),
          IconButton(
            tooltip: 'Shopping list',
            icon: const Icon(Icons.shopping_cart_outlined),
            onPressed: () => context.push('/shopping'),
          ),
        ],
      ),
      body: Column(
        children: [
          const FilterBar(),
          Expanded(
            child: recipes.when(
              data: (recipes) => recipes.isEmpty
                  ? const EmptyState(
                      message: 'No recipes match.',
                      icon: Icons.search_off,
                    )
                  : ListView(
                      padding: const EdgeInsets.all(8),
                      children: [
                        for (final recipe in recipes)
                          RecipeCard(
                            recipe: recipe,
                            onTap: () => context.push('/recipe/${recipe.id}'),
                          ),
                      ],
                    ),
              error: (error, _) => ErrorView(error: error),
              loading: () => const Center(child: CircularProgressIndicator()),
            ),
          ),
        ],
      ),
    );
  }
}
