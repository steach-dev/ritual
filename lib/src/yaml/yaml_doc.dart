import 'dart:convert';

/// A problem in a YAML document at a [path] such as `layers[1].may_import[0]`.
class PathError {
  const PathError(this.path, this.message);

  final String path;
  final String message;

  @override
  String toString() => path.isEmpty ? message : '$path: $message';
}

/// A YAML value plus where it sits in the document; reports problems against that path.
class CheckedNode {
  CheckedNode(this.value, this.path, this.errors);

  final Object? value;
  final String path;
  final List<PathError> errors;

  bool get isMissing => value == null;

  void fail(String message) => errors.add(PathError(path, message));

  CheckedNode operator [](String key) => CheckedNode(
    switch (value) {
      final Map<Object?, Object?> map => map[key],
      _ => null,
    },
    path.isEmpty ? key : '$path.$key',
    errors,
  );

  /// True when this node is a mapping; reports a non-mapping and every key outside [allowed].
  bool isMappingOf(Set<String> allowed) {
    final node = value;
    if (node == null) return false;
    if (node is! Map<Object?, Object?>) {
      fail('expected a mapping');
      return false;
    }
    for (final key in node.keys.where((key) => !allowed.contains(key))) {
      this['$key'].fail('unknown key (expected one of: ${allowed.join(', ')})');
    }
    return true;
  }

  List<CheckedNode> items() => switch (value) {
    null => const [],
    final List<Object?> list => [
      for (var index = 0; index < list.length; index++)
        CheckedNode(list[index], '$path[$index]', errors),
    ],
    _ => _failed('expected a list', const []),
  };

  String? string({bool required = false}) => switch (value) {
    null => required ? _failed('required', null) : null,
    final String text => text,
    _ => _failed('expected a string', null),
  };

  List<String> strings() => [for (final item in items()) ?item.string()];

  int? positiveInt({bool required = false}) => switch (value) {
    null => required ? _failed('required', null) : null,
    final int number when number > 0 => number,
    final other => _failed('expected a positive integer, got $other', null),
  };

  /// The value as plain JSON data (YAML maps become `Map<String, Object?>`), so it can be
  /// written back and compared.
  Object? get json => jsonDecode(jsonEncode(value));

  int? nonNegativeInt() => switch (value) {
    null => null,
    final int number when number >= 0 => number,
    final other => _failed(
      'expected 0 or a positive integer, got $other',
      null,
    ),
  };

  /// One of [values], matched by [label] (default: the enum name).
  T? choice<T extends Enum>(
    List<T> values, {
    String Function(T value)? label,
    bool required = false,
  }) {
    String nameOf(T value) => label == null ? value.name : label(value);
    final text = string(required: required);
    if (text == null) return null;
    for (final candidate in values) {
      if (nameOf(candidate) == text) return candidate;
    }
    return _failed(
      'expected one of: ${values.map(nameOf).join(', ')}, got $text',
      null,
    );
  }

  double? positiveNumber() => switch (value) {
    null => null,
    final num number when number > 0 => number.toDouble(),
    final other => _failed('expected a positive number, got $other', null),
  };

  bool? boolean() => switch (value) {
    null => null,
    final bool flag => flag,
    final other => _failed('expected true or false, got $other', null),
  };

  T _failed<T>(String message, T fallback) {
    fail(message);
    return fallback;
  }
}

/// Writes [map] as block YAML at [indent]: stable key order, strings double-quoted (so globs like
/// `**/*.g.dart` never need YAML escaping rules).
void writeBlockYaml(
  StringBuffer out,
  Map<String, Object?> map, [
  int indent = 0,
]) => _writeMap(out, map, indent);

void _writeMap(StringBuffer out, Map<String, Object?> map, int indent) {
  for (final MapEntry(:key, :value) in map.entries) {
    out.write('${' ' * indent}$key:');
    _writeValue(out, value, indent);
  }
}

void _writeValue(StringBuffer out, Object? value, int indent) {
  switch (value) {
    case final Map<String, Object?> map when map.isNotEmpty:
      out.writeln();
      _writeMap(out, map, indent + 2);
    case final List<Object?> list when list.isNotEmpty:
      out.writeln();
      _writeList(out, list, indent + 2);
    default:
      out.writeln(' ${_scalar(value)}');
  }
}

void _writeList(StringBuffer out, List<Object?> list, int indent) {
  for (final item in list) {
    out.write('${' ' * indent}-');
    if (item is Map<String, Object?> && item.isNotEmpty) {
      var first = true;
      for (final MapEntry(:key, :value) in item.entries) {
        out.write(first ? ' $key:' : '${' ' * (indent + 2)}$key:');
        first = false;
        _writeValue(out, value, indent + 2);
      }
    } else {
      out.writeln(' ${_scalar(item)}');
    }
  }
}

String _scalar(Object? value) => switch (value) {
  null => 'null',
  final String text => jsonEncode(text),
  Map<Object?, Object?>() => '{}',
  List<Object?>() => '[]',
  _ => '$value',
};
