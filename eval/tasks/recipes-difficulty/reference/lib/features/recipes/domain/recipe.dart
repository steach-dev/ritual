import 'package:freezed_annotation/freezed_annotation.dart';

import 'difficulty.dart';
import 'ingredient.dart';

part 'recipe.freezed.dart';

@freezed
abstract class Recipe with _$Recipe {
  const factory Recipe({
    required String id,
    required String title,
    required int minutes,
    required int servings,
    @Default([]) List<String> tags,
    @Default([]) List<Ingredient> ingredients,
    @Default([]) List<String> steps,
    @Default(Difficulty.medium) Difficulty difficulty,
  }) = _Recipe;
}
