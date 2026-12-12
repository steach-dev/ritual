import 'ellipsis.dart';

/// Shortens [text] to at most [maxLength] characters, ending with [ellipsis] when cut.
String truncate(String text, int maxLength) {
  if (maxLength < 1) throw RangeError.range(maxLength, 1, null, 'maxLength');
  if (text.length <= maxLength) return text;
  return '${text.substring(0, maxLength - 1).trimRight()}$ellipsis';
}

/// Like [truncate], but cuts at the last whole word that fits.
String truncateWords(String text, int maxLength) {
  if (text.length <= maxLength) return text;
  final cut = text.substring(0, maxLength - 1);
  final space = cut.lastIndexOf(' ');
  return '${(space > 0 ? cut.substring(0, space) : cut).trimRight()}$ellipsis';
}
