import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'features/recipes/presentation/recipe_detail_screen.dart';
import 'features/recipes/presentation/recipes_screen.dart';
import 'features/shopping_list/presentation/shopping_list_screen.dart';

GoRouter buildRouter() => GoRouter(
  routes: [
    GoRoute(
      path: '/',
      builder: (_, _) => const RecipesScreen(),
      routes: [
        GoRoute(
          path: 'recipe/:id',
          builder: (_, state) =>
              RecipeDetailScreen(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: 'shopping',
          builder: (_, _) => const ShoppingListScreen(),
        ),
      ],
    ),
  ],
);

class App extends StatefulWidget {
  const App({super.key});

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  final _router = buildRouter();

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'Recipes',
    theme: appTheme,
    routerConfig: _router,
  );
}
