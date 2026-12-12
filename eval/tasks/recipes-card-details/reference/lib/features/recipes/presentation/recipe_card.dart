import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format/quantity.dart';
import '../../favorites/application/favorites_notifier.dart';
import '../domain/recipe.dart';

/// A recipe in the list: title, cooking time and the favourite button.
class RecipeCard extends ConsumerWidget {
  const RecipeCard({super.key, required this.recipe, this.onTap});

  final Recipe recipe;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favorite = ref.watch(favoritesProvider).contains(recipe.id);
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                recipe.title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Row(
                children: [
                  // Wraps onto more lines on narrow screens instead of overflowing.
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _Detail(
                          icon: Icons.timer_outlined,
                          text: formatMinutes(recipe.minutes),
                        ),
                        _Detail(
                          icon: Icons.people_outline,
                          text: '${recipe.servings} servings',
                        ),
                        for (final tag in recipe.tags)
                          Chip(
                            label: Text(tag),
                            visualDensity: VisualDensity.compact,
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: favorite
                        ? 'Remove from favorites'
                        : 'Add to favorites',
                    icon: Icon(
                      favorite ? Icons.favorite : Icons.favorite_border,
                    ),
                    onPressed: () =>
                        ref.read(favoritesProvider.notifier).toggle(recipe.id),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [Icon(icon, size: 16), const SizedBox(width: 4), Text(text)],
  );
}
