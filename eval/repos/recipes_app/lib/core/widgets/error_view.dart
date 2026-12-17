import 'package:material_ui/material_ui.dart';

/// Shown when loading failed.
class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) => Center(
    child: Text(
      'Something went wrong: $error',
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
  );
}
