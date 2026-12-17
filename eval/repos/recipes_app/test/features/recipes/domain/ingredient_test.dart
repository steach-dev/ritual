import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_app/features/recipes/domain/ingredient.dart';

void main() {
  test('scaled multiplies the quantity only', () {
    const flour = Ingredient(name: 'flour', quantity: 200, unit: 'g');
    expect(
      flour.scaled(1.5),
      const Ingredient(name: 'flour', quantity: 300, unit: 'g'),
    );
  });
}
