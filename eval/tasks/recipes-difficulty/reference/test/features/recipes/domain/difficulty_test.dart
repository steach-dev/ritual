import 'package:flutter_test/flutter_test.dart';

import 'package:recipes_app/features/recipes/domain/difficulty.dart';
import 'package:recipes_app/features/recipes/domain/recipe.dart';

void main() {
  test('default', () {
    expect(
      const Recipe(id: 'x', title: 't', minutes: 1, servings: 1).difficulty,
      Difficulty.medium,
    );
  });
}
