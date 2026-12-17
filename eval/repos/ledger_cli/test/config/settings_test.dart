import 'package:ledger_cli/ledger_cli.dart';
import 'package:test/test.dart';

void main() {
  test('defaults', () {
    final settings = Settings.fromEnvironment({'HOME': '/home/ada'});
    expect(settings.file.path, '/home/ada/.ledger.csv');
    expect(settings.currency, Currency.eur);
  });

  test('environment overrides', () {
    final settings = Settings.fromEnvironment({
      'LEDGER_FILE': '/tmp/l.csv',
      'LEDGER_CURRENCY': 'gbp',
    });
    expect(settings.file.path, '/tmp/l.csv');
    expect(settings.currency, Currency.gbp);
  });
}
