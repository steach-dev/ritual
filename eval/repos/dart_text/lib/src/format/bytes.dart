const _units = ['B', 'KB', 'MB', 'GB', 'TB'];

/// Human-readable size with binary steps (1 KB = 1024 B) and one decimal above bytes:
/// `512 B`, `1.5 KB`, `3.0 MB`.
String formatBytes(int bytes) {
  if (bytes < 0) throw RangeError.range(bytes, 0, null, 'bytes');
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < _units.length - 1) {
    value /= 1024;
    unit++;
  }
  return unit == 0 ? '$bytes B' : '${value.toStringAsFixed(1)} ${_units[unit]}';
}

/// Size in whole kilobytes, rounded down.
@Deprecated('Use formatBytes, which picks the unit and keeps one decimal.')
String humanBytes(int bytes) => '${bytes ~/ 1024}k';
