import 'package:app_ui/app_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'home_screen.dart';

void main() => runApp(
  MaterialApp(
    theme: ThemeData(extensions: const [AppColors.light]),
    home: const HomeScreen(),
  ),
);
