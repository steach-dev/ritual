/// `1 file`, `3 files`; [plural] defaults to [singular] plus `s`.
String pluralize(int count, String singular, {String? plural}) =>
    '$count ${count == 1 ? singular : plural ?? '${singular}s'}';
