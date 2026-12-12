import 'entry.dart';

/// Which entries a command looks at. Every field is optional; [from] and [to] are inclusive days.
class EntryFilter {
  const EntryFilter({this.from, this.to, this.category, this.tag});

  final DateTime? from;
  final DateTime? to;
  final String? category;
  final String? tag;

  bool matches(Entry entry) =>
      (from == null || !entry.date.isBefore(from!)) &&
      (to == null || entry.date.isBefore(to!)) &&
      (category == null || entry.category == category) &&
      (tag == null || entry.tags.contains(tag));
}
