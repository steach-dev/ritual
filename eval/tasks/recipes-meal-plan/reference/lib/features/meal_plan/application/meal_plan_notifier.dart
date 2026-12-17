import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/planned_meal.dart';

/// Meals planned, one per calendar day, ordered by day.
class MealPlanNotifier extends Notifier<List<PlannedMeal>> {
  @override
  List<PlannedMeal> build() => const [];

  /// Plans [recipeId] on [day], replacing whatever was planned that day.
  void plan(DateTime day, String recipeId) {
    final date = _dayOf(day);
    state = [
      for (final meal in state)
        if (meal.day != date) meal,
      PlannedMeal(day: date, recipeId: recipeId),
    ]..sort((a, b) => a.day.compareTo(b.day));
  }

  void unplan(DateTime day) {
    final date = _dayOf(day);
    state = [
      for (final meal in state)
        if (meal.day != date) meal,
    ];
  }

  static DateTime _dayOf(DateTime moment) =>
      DateTime(moment.year, moment.month, moment.day);
}

final mealPlanProvider = NotifierProvider<MealPlanNotifier, List<PlannedMeal>>(
  MealPlanNotifier.new,
);
