import 'package:dart_frog/dart_frog.dart';
import 'package:test/test.dart';

import '../support/api_harness.dart';

import '../../routes/index.dart' as route;

void main() {
  test('health', () async {
    final response = route.onRequest(ApiHarness().context(HttpMethod.get, '/'));
    expect(await response.json(), {'status': 'ok'});
  });
}
