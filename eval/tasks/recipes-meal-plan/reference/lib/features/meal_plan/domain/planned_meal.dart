import 'package:freezed_annotation/freezed_annotation.dart';

part 'planned_meal.freezed.dart';

/// The recipe planned for one calendar day.
@freezed
abstract class PlannedMeal with _$PlannedMeal {
  const factory PlannedMeal({required DateTime day, required String recipeId}) =
      _PlannedMeal;
}
