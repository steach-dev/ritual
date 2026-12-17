import 'package:ledger_cli/ledger_cli.dart';

/// A ledger in memory with captured output; "today" is 2026-03-15.
class Harness {
  Harness({List<Entry> entries = const [], Currency currency = Currency.eur})
    : store = MemoryStore(entries) {
    context = CliContext(
      store: store,
      out: out,
      today: () => DateTime(2026, 3, 15, 9, 30),
      currency: currency,
    );
  }

  final MemoryStore store;
  final out = StringBuffer();
  late final CliContext context;

  /// Runs `ledger <arguments>`.
  Future<int?> run(List<String> arguments) =>
      buildRunner(context).run(arguments);

  /// Output lines, trailing blanks dropped.
  List<String> get lines => out.toString().trimRight().split('\n');
}

/// An entry on [day] (yyyy-mm-dd).
Entry entry(
  int id,
  String day,
  int cents,
  String category, {
  String note = '',
  Set<String> tags = const {},
}) => Entry(
  id: id,
  date: DateTime.parse(day),
  amountCents: cents,
  category: category,
  note: note,
  tags: tags,
);
