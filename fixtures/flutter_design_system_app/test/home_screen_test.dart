import 'package:app_ui/app_ui.dart';
import 'package:flutter_design_system_app/home_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('shows the continue action', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: const [AppColors.light]),
        home: const HomeScreen(),
      ),
    );
    expect(find.text('Continue'), findsOneWidget);
  });
}
