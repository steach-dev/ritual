import 'package:material_ui/material_ui.dart';
import 'package:mix/mix.dart';

import '../theme/tokens.dart';

/// A brand-colored card with a label.
class PrimaryCard extends StatelessWidget {
  const PrimaryCard({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Box(
    style: BoxStyler().color(brandPrimary()).padding(.all(spaceMd())),
    child: StyledText(label),
  );
}
