import 'dart:io';

import '../model/entry.dart';
import '../parse/csv.dart';
import 'entry_codec.dart';
import 'ledger_store.dart';

/// Keeps entries in a CSV file with an [entryHeader] row. A missing file is an empty ledger.
class CsvStore implements LedgerStore {
  CsvStore(this.file);

  final File file;

  @override
  List<Entry> load() {
    if (!file.existsSync()) return [];
    return [
      for (final line in file.readAsLinesSync().skip(1))
        if (line.trim().isNotEmpty) entryFromFields(parseCsvLine(line)),
    ];
  }

  @override
  void save(List<Entry> entries) {
    file.parent.createSync(recursive: true);
    final lines = [
      encodeCsvLine(entryHeader),
      for (final entry in entries) encodeCsvLine(entryToFields(entry)),
    ];
    file.writeAsStringSync('${lines.join('\n')}\n');
  }
}
