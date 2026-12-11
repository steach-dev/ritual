import 'package:material_ui/material_ui.dart';

import '../tokens/app_colors.dart';

/// A padded surface for grouped content.
class AppCard extends StatelessWidget {
  const AppCard({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    return Card(
      color: colors.surface,
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
  }
}
