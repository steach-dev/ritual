/// Compact duration: `45s`, `3m 05s`, `2h 07m`.
String formatDuration(Duration duration) {
  if (duration.isNegative) return '-${formatDuration(-duration)}';
  final hours = duration.inHours;
  final minutes = duration.inMinutes % 60;
  final seconds = duration.inSeconds % 60;
  String two(int value) => value.toString().padLeft(2, '0');
  if (hours > 0) return '${hours}h ${two(minutes)}m';
  if (minutes > 0) return '${minutes}m ${two(seconds)}s';
  return '${seconds}s';
}
