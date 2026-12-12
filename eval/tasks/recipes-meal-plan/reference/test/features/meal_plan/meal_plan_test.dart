import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:recipes_app/features/meal_plan/application/meal_plan_notifier.dart';

void main() {
  test('plan', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container
        .read(mealPlanProvider.notifier)
        .plan(DateTime(2026, 3, 2, 12), 'r1');
    expect(container.read(mealPlanProvider).single.day, DateTime(2026, 3, 2));
  });
}
