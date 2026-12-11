import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_bloc_app/counter/counter_cubit.dart';
import 'package:flutter_bloc_app/counter/counter_page.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('increment emits the next value', () {
    final cubit = CounterCubit()..increment();
    expect(cubit.state, 1);
  });

  testWidgets('counter page matches golden after one tap', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider(
          create: (_) => CounterCubit(),
          child: const CounterPage(),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Increment'));
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
    await expectLater(
      find.byType(CounterPage),
      matchesGoldenFile('goldens/counter_page.png'),
    );
  });
}
