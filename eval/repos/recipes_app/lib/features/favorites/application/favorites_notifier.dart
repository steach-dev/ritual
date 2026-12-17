import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ids of the recipes marked as favourite.
class FavoritesNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  void toggle(String recipeId) => state = state.contains(recipeId)
      ? (state.toSet()..remove(recipeId))
      : {...state, recipeId};
}

final favoritesProvider = NotifierProvider<FavoritesNotifier, Set<String>>(
  FavoritesNotifier.new,
);
