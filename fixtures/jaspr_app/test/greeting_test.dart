import 'package:jaspr_app/greeting.dart';
import 'package:jaspr_test/jaspr_test.dart';

void main() {
  testComponents('shows the greeting', (tester) async {
    tester.pumpComponent(const Greeting());

    expect(find.text('Hello from Jaspr'), findsOneComponent);
  });
}
