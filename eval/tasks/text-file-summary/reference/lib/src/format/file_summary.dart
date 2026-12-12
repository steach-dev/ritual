import '../wrap/truncate.dart';
import 'bytes.dart';

/// `report.pdf (1.5 KB)`: [name], shortened to 20 characters, and its size.
String fileSummary(String name, int bytes) =>
    '${truncate(name, 20)} (${formatBytes(bytes)})';
