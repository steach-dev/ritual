import 'package:jaspr/server.dart';
import 'package:jaspr_app/greeting.dart';

void main() {
  Jaspr.initializeApp();
  runApp(const Document(title: 'Fixture', body: Greeting()));
}
