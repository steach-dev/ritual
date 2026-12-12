/// [count] with the right noun form: `1 day`, `3 days`.
String plural(int count, String singular, [String? pluralForm]) =>
    '$count ${count == 1 ? singular : pluralForm ?? '${singular}s'}';
