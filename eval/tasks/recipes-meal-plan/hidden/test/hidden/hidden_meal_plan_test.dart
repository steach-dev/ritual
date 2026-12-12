import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:recipes_app/features/meal_plan/application/meal_plan_notifier.dart';
import 'package:recipes_app/features/meal_plan/domain/planned_meal.dart';

void main() {
  late ProviderContainer container;
  setUp(() {
    container = ProviderContainer();
    addTearDown(container.dispose);
  });

  test('value equality and copyWith', () {
    final meal = PlannedMeal(day: DateTime(2026, 3, 2), recipeId: 'r1');
    expect(meal, PlannedMeal(day: DateTime(2026, 3, 2), recipeId: 'r1'));
    expect(meal.copyWith(recipeId: 'r2').recipeId, 'r2');
  });

  test('starts empty', () {
    expect(container.read(mealPlanProvider), isEmpty);
  });

  test('one meal per day, ordered by day', () {
    container.read(mealPlanProvider.notifier)
      ..plan(DateTime(2026, 3, 3, 18), 'r2')
      ..plan(DateTime(2026, 3, 2), 'r1')
      ..plan(DateTime(2026, 3, 3, 7), 'r4');
    expect(container.read(mealPlanProvider), [
      PlannedMeal(day: DateTime(2026, 3, 2), recipeId: 'r1'),
      PlannedMeal(day: DateTime(2026, 3, 3), recipeId: 'r4'),
    ]);
  });

  test('unplan removes that day', () {
    container.read(mealPlanProvider.notifier)
      ..plan(DateTime(2026, 3, 2), 'r1')
      ..plan(DateTime(2026, 3, 3), 'r4')
      ..unplan(DateTime(2026, 3, 2, 9));
    expect(
      [for (final meal in container.read(mealPlanProvider)) meal.recipeId],
      ['r4'],
    );
  });
}
