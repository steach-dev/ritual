import '../model/entry.dart';

/// Where entries are kept between runs.
abstract interface class LedgerStore {
  List<Entry> load();

  void save(List<Entry> entries);
}
