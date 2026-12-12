import 'dart:io';

import '../model/currency.dart';

/// Where the ledger file is and which currency to print, from the environment.
class Settings {
  const Settings({required this.file, required this.currency});

  /// `LEDGER_FILE` (default `$HOME/.ledger.csv`) and `LEDGER_CURRENCY` (default eur).
  factory Settings.fromEnvironment(Map<String, String> environment) {
    final home = environment['HOME'] ?? '.';
    return Settings(
      file: File(environment['LEDGER_FILE'] ?? '$home/.ledger.csv'),
      currency: Currency.parse(environment['LEDGER_CURRENCY'] ?? 'eur'),
    );
  }

  final File file;
  final Currency currency;
}
