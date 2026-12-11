import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import 'core/theme/app_theme.dart';
import 'features/profile/presentation/profile_screen.dart';

final _router = GoRouter(
  routes: [
    GoRoute(path: '/', builder: (context, state) => const ProfileScreen()),
  ],
);

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) =>
      MaterialApp.router(theme: appTheme, routerConfig: _router);
}
