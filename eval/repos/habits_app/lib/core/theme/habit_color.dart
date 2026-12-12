import 'package:material_ui/material_ui.dart';

/// The colours a habit can have.
enum HabitColor {
  teal(Colors.teal),
  orange(Colors.orange),
  indigo(Colors.indigo),
  pink(Colors.pink);

  const HabitColor(this.color);

  final Color color;
}
