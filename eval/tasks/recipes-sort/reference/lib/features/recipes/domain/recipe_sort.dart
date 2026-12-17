/// How the recipe list is ordered.
enum RecipeSort {
  name('Name'),
  quickest('Quickest');

  const RecipeSort(this.label);

  final String label;
}
