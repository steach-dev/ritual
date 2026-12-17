import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// The page heading.
class Greeting extends StatelessComponent {
  const Greeting({super.key});

  @override
  Component build(BuildContext context) =>
      h1([Component.text('Hello from Jaspr')]);
}
