import 'package:material_ui/material_ui.dart';
import 'package:mix/mix.dart';

import 'tokens.dart';

/// Provides the token values to everything below it.
class AppScope extends StatelessWidget {
  const AppScope({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => MixScope(
    colors: {brandPrimary: const Color(0xFF3D5AFE)},
    spaces: {spaceMd: 16.0},
    child: child,
  );
}
