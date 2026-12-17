import 'package:freezed_annotation/freezed_annotation.dart';

import 'recipe.dart';
import 'recipe_sort.dart';

part 'recipe_filter.freezed.dart';

/// What the recipe list shows.
@freezed
abstract class RecipeFilter with _$RecipeFilter {
  const factory RecipeFilter({
    @Default('') String query,
    String? tag,
    @Default(false) bool favoritesOnly,
    @Default(RecipeSort.name) RecipeSort sort,
  }) = _RecipeFilter;

  const RecipeFilter._();

  /// Whether [recipe] passes; [favorites] are the ids marked as favourite.
  bool matches(Recipe recipe, {required Set<String> favorites}) =>
      recipe.title.toLowerCase().contains(query.trim().toLowerCase()) &&
      (tag == null || recipe.tags.contains(tag)) &&
      (!favoritesOnly || favorites.contains(recipe.id));

  /// Orders two recipes by [sort].
  int compare(Recipe a, Recipe b) {
    final byTitle = a.title.toLowerCase().compareTo(b.title.toLowerCase());
    return switch (sort) {
      RecipeSort.name => byTitle,
      RecipeSort.quickest =>
        a.minutes != b.minutes ? a.minutes.compareTo(b.minutes) : byTitle,
    };
  }
}
