import 'package:flutter_test/flutter_test.dart';

import 'package:recipes_app/features/recipes/domain/difficulty.dart';
import 'package:recipes_app/features/recipes/domain/recipe.dart';
import 'package:recipes_app/features/recipes/presentation/recipe_detail_screen.dart';

import '../support/pump_screen.dart';

void main() {
  const plain = Recipe(id: 'x', title: 'Toast', minutes: 5, servings: 1);

  test('defaults to medium', () {
    expect(plain.difficulty, Difficulty.medium);
  });

  test('part of copyWith and equality', () {
    final hard = plain.copyWith(difficulty: Difficulty.hard);
    expect(hard.difficulty, Difficulty.hard);
    expect(hard, isNot(plain));
  });

  testWidgets('shown on the recipe screen', (tester) async {
    await pumpScreen(
      tester,
      const RecipeDetailScreen(id: 'x'),
      recipes: [plain.copyWith(difficulty: Difficulty.hard)],
    );
    expect(find.text('Difficulty: Hard'), findsOneWidget);
  });
}
