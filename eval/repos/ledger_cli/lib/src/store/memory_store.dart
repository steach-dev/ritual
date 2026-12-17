import '../model/entry.dart';
import 'ledger_store.dart';

/// Keeps entries in memory; for tests and dry runs.
class MemoryStore implements LedgerStore {
  MemoryStore([List<Entry> entries = const []]) : _entries = [...entries];

  List<Entry> _entries;

  /// What was saved last.
  List<Entry> get entries => List.unmodifiable(_entries);

  @override
  List<Entry> load() => [..._entries];

  @override
  void save(List<Entry> entries) => _entries = [...entries];
}
