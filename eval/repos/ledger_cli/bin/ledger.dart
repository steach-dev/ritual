import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:ledger_cli/ledger_cli.dart';

Future<void> main(List<String> arguments) async {
  final settings = Settings.fromEnvironment(Platform.environment);
  final runner = buildRunner(
    CliContext(
      store: CsvStore(settings.file),
      out: stdout,
      today: DateTime.now,
      currency: settings.currency,
    ),
  );
  try {
    exitCode = await runner.run(arguments) ?? 0;
  } on UsageException catch (error) {
    stderr.writeln(error);
    exitCode = 64;
  } on FormatException catch (error) {
    stderr.writeln('ledger: ${error.message}');
    exitCode = 65;
  }
}
