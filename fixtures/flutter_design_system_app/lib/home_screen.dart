import 'package:app_ui/app_ui.dart';
import 'package:material_ui/material_ui.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: AppCard(
        child: AppButton(label: 'Continue', onPressed: () {}),
      ),
    ),
  );
}
