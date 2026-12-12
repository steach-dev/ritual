import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../application/recipe_providers.dart';

/// Search field and the favourites switch above the recipe list.
class FilterBar extends ConsumerWidget {
  const FilterBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(recipeFilterProvider);
    final notifier = ref.read(recipeFilterProvider.notifier);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search recipes',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: notifier.setQuery,
            ),
          ),
          const SizedBox(width: 8),
          FilterChip(
            label: const Text('Favorites'),
            selected: filter.favoritesOnly,
            onSelected: notifier.showFavoritesOnly,
          ),
        ],
      ),
    );
  }
}
