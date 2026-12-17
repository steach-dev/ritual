import 'ledger.dart';
import 'model/currency.dart';
import 'store/ledger_store.dart';

/// What every command works with: the ledger, where to print, today's date and the currency.
class CliContext {
  CliContext({
    required LedgerStore store,
    required this.out,
    required this.today,
    this.currency = Currency.eur,
  }) : ledger = Ledger(store);

  final Ledger ledger;
  final StringSink out;
  final DateTime Function() today;
  final Currency currency;
}
