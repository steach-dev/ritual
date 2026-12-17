import 'package:freezed_annotation/freezed_annotation.dart';

part 'ingredient.freezed.dart';

/// An amount of something: `200 g flour`, `2 eggs` (empty [unit]).
@freezed
abstract class Ingredient with _$Ingredient {
  const factory Ingredient({
    required String name,
    required double quantity,
    @Default('') String unit,
  }) = _Ingredient;

  const Ingredient._();

  /// This ingredient for [factor] times as many servings.
  Ingredient scaled(double factor) => copyWith(quantity: quantity * factor);
}
