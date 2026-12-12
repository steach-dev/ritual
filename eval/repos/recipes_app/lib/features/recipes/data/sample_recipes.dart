import '../domain/ingredient.dart';
import '../domain/recipe.dart';

const sampleRecipes = [
  Recipe(
    id: 'r1',
    title: 'Shakshuka',
    minutes: 30,
    servings: 2,
    tags: ['breakfast', 'vegetarian'],
    ingredients: [
      Ingredient(name: 'eggs', quantity: 4),
      Ingredient(name: 'tomatoes', quantity: 400, unit: 'g'),
      Ingredient(name: 'onion', quantity: 1),
      Ingredient(name: 'paprika', quantity: 1, unit: 'tsp'),
    ],
    steps: [
      'Soften the onion.',
      'Add tomatoes and paprika.',
      'Poach the eggs in the sauce.',
    ],
  ),
  Recipe(
    id: 'r2',
    title: 'Lentil soup',
    minutes: 45,
    servings: 4,
    tags: ['soup', 'vegan'],
    ingredients: [
      Ingredient(name: 'red lentils', quantity: 250, unit: 'g'),
      Ingredient(name: 'carrots', quantity: 2),
      Ingredient(name: 'stock', quantity: 1.5, unit: 'l'),
    ],
    steps: ['Chop the carrots.', 'Simmer everything for 30 minutes.', 'Blend.'],
  ),
  Recipe(
    id: 'r3',
    title: 'Pancakes',
    minutes: 20,
    servings: 4,
    tags: ['breakfast', 'sweet'],
    ingredients: [
      Ingredient(name: 'flour', quantity: 200, unit: 'g'),
      Ingredient(name: 'milk', quantity: 300, unit: 'ml'),
      Ingredient(name: 'eggs', quantity: 2),
    ],
    steps: ['Whisk into a batter.', 'Fry thin pancakes.'],
  ),
  Recipe(
    id: 'r4',
    title: 'Green curry',
    minutes: 35,
    servings: 3,
    tags: ['dinner', 'spicy'],
    ingredients: [
      Ingredient(name: 'coconut milk', quantity: 400, unit: 'ml'),
      Ingredient(name: 'chicken', quantity: 500, unit: 'g'),
      Ingredient(name: 'green curry paste', quantity: 2, unit: 'tbsp'),
    ],
    steps: [
      'Fry the paste.',
      'Add coconut milk and chicken.',
      'Simmer 20 minutes.',
    ],
  ),
  Recipe(
    id: 'r5',
    title: 'Banana bread',
    minutes: 70,
    servings: 8,
    tags: ['baking', 'sweet'],
    ingredients: [
      Ingredient(name: 'bananas', quantity: 3),
      Ingredient(name: 'flour', quantity: 250, unit: 'g'),
      Ingredient(name: 'butter', quantity: 100, unit: 'g'),
    ],
    steps: [
      'Mash the bananas.',
      'Mix everything.',
      'Bake 60 minutes at 175 C.',
    ],
  ),
];
