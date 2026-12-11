import 'package:flutter_mix_app/theme/app_scope.dart';
import 'package:flutter_mix_app/widgets/primary_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('shows its label', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: AppScope(child: PrimaryCard(label: 'Welcome')),
      ),
    );
    expect(find.text('Welcome'), findsOneWidget);
  });
}
