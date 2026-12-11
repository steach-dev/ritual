import 'package:material_ui/material_ui.dart';

import 'theme/app_scope.dart';
import 'widgets/primary_card.dart';

void main() => runApp(
  const MaterialApp(
    home: AppScope(
      child: Scaffold(body: PrimaryCard(label: 'Welcome')),
    ),
  ),
);
